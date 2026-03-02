import 'dotenv/config';
import express from 'express';
import Stripe from 'stripe';
import { createClient } from '@supabase/supabase-js';

const app = express();
const stripe = new Stripe(process.env.STRIPE_SECRET_KEY);
const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY
);

const PLATFORM_FEE_PERCENT = Math.min(100, Math.max(0, Number(process.env.PLATFORM_FEE_PERCENT) || 0));

// Stripe webhook needs raw body – register before json()
app.post('/webhooks/stripe', express.raw({ type: 'application/json' }), async (req, res) => {
  const sig = req.headers['stripe-signature'];
  let event;
  try {
    event = stripe.webhooks.constructEvent(
      req.body,
      sig,
      process.env.STRIPE_WEBHOOK_SECRET
    );
  } catch (e) {
    return res.status(400).send(`Webhook Error: ${e.message}`);
  }
  if (event.type === 'payment_intent.succeeded') {
    const pi = event.data.object;
    const amount = pi.amount;
    const platformFeeCents = Math.round(amount * PLATFORM_FEE_PERCENT / 100);
    await supabase.from('cheese_payments').insert({
      user_id: pi.metadata?.user_id || null,
      stripe_payment_intent_id: pi.id,
      amount_cents: amount,
      platform_fee_cents: platformFeeCents,
      status: 'succeeded',
    });
  }
  if (event.type === 'customer.subscription.updated' || event.type === 'customer.subscription.deleted') {
    const sub = event.data.object;
    const customerId = sub.customer;
    const { data: profiles } = await supabase.from('cheese_profiles').select('id').eq('stripe_customer_id', customerId).limit(1);
    if (profiles?.length) {
      const active = sub.status === 'active';
      await supabase.from('cheese_profiles').update({
        subscription_active: active,
        subscription_expires_at: active && sub.current_period_end ? new Date(sub.current_period_end * 1000).toISOString() : null,
        updated_at: new Date().toISOString(),
      }).eq('id', profiles[0].id);
    }
  }
  res.json({ received: true });
});

app.use(express.json());

app.get('/config', (req, res) => {
  res.json({
    publishableKey: process.env.STRIPE_PUBLISHABLE_KEY,
    platformFeePercent: PLATFORM_FEE_PERCENT,
  });
});

app.post('/create-payment-intent', async (req, res) => {
  try {
    const { amount_cents = 100, currency = 'usd', user_id } = req.body;
    if (process.env.REQUIRE_SUBSCRIPTION === '1' && user_id) {
      const { data: profile } = await supabase.from('cheese_profiles').select('subscription_active').eq('id', user_id).single();
      if (!profile?.subscription_active) {
        return res.status(402).json({ error: 'subscription_required', message: 'An active subscription is required to pay to unblock.' });
      }
    }
    const paymentIntent = await stripe.paymentIntents.create({
      amount: amount_cents,
      currency,
      automatic_payment_methods: { enabled: true },
      metadata: { user_id: user_id || '' },
    });
    res.json({
      clientSecret: paymentIntent.client_secret,
      publishableKey: process.env.STRIPE_PUBLISHABLE_KEY,
    });
  } catch (e) {
    res.status(400).json({ error: e.code || 'error', message: e.message });
  }
});

app.post('/unblock-session', async (req, res) => {
  try {
    const { duration_minutes, user_id, payment_intent_id } = req.body;
    if (!user_id) return res.status(400).json({ error: 'user_id required' });
    const { data, error } = await supabase.from('cheese_unblock_sessions').insert({
      user_id,
      payment_id: payment_intent_id,
      expires_at: new Date(Date.now() + (duration_minutes || 30) * 60 * 1000).toISOString(),
    }).select('id').single();
    if (error) return res.status(400).json({ error: error.message });
    res.json({ session_id: data.id });
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

// ----- Stats & dashboard -----
app.get('/stats', async (req, res) => {
  try {
    const { user_id } = req.query;
    if (!user_id) return res.status(400).json({ error: 'user_id required' });
    const now = new Date();
    const weekStart = new Date(now);
    weekStart.setDate(weekStart.getDate() - weekStart.getDay());
    weekStart.setHours(0, 0, 0, 0);
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);

    const { data: payments } = await supabase
      .from('cheese_payments')
      .select('amount_cents, platform_fee_cents, created_at')
      .eq('user_id', user_id)
      .eq('status', 'succeeded');

    const totalSpentCents = (payments || []).reduce((s, p) => s + (p.amount_cents || 0), 0);
    const totalPlatformFeeCents = (payments || []).reduce((s, p) => s + (p.platform_fee_cents || 0), 0);
    const thisWeekCents = (payments || []).filter(p => new Date(p.created_at) >= weekStart).reduce((s, p) => s + (p.amount_cents || 0), 0);
    const thisMonthCents = (payments || []).filter(p => new Date(p.created_at) >= monthStart).reduce((s, p) => s + (p.amount_cents || 0), 0);
    const unblocksCount = (payments || []).length;

    const { data: goalRow } = await supabase
      .from('cheese_savings_goals')
      .select('target_cents, period')
      .eq('user_id', user_id)
      .single();

    const periodSpent = goalRow?.period === 'week' ? thisWeekCents : thisMonthCents;
    const targetCents = goalRow?.target_cents ?? 0;
    const savedCents = Math.max(0, targetCents - periodSpent);

    res.json({
      totalSpentCents,
      totalPlatformFeeCents,
      thisWeekCents,
      thisMonthCents,
      unblocksCount,
      savingsGoal: goalRow ? { targetCents: goalRow.target_cents, period: goalRow.period } : null,
      savedThisPeriodCents: goalRow ? savedCents : null,
    });
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

app.get('/savings-goal', async (req, res) => {
  try {
    const { user_id } = req.query;
    if (!user_id) return res.status(400).json({ error: 'user_id required' });
    const { data, error } = await supabase.from('cheese_savings_goals').select('*').eq('user_id', user_id).single();
    if (error && error.code !== 'PGRST116') return res.status(400).json({ error: error.message });
    res.json(data || null);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

app.post('/savings-goal', async (req, res) => {
  try {
    const { user_id, target_cents, period = 'month' } = req.body;
    if (!user_id || target_cents == null) return res.status(400).json({ error: 'user_id and target_cents required' });
    const { data, error } = await supabase.from('cheese_savings_goals').upsert(
      { user_id, target_cents: Math.max(0, target_cents), period: period === 'week' ? 'week' : 'month', updated_at: new Date().toISOString() },
      { onConflict: 'user_id' }
    ).select().single();
    if (error) return res.status(400).json({ error: error.message });
    res.json(data);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

app.get('/payments', async (req, res) => {
  try {
    const { user_id, limit = 20 } = req.query;
    if (!user_id) return res.status(400).json({ error: 'user_id required' });
    const { data, error } = await supabase
      .from('cheese_payments')
      .select('id, amount_cents, status, created_at')
      .eq('user_id', user_id)
      .order('created_at', { ascending: false })
      .limit(Number(limit));
    if (error) return res.status(400).json({ error: error.message });
    res.json(data || []);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

app.get('/subscription/status', async (req, res) => {
  try {
    const { user_id } = req.query;
    if (!user_id) return res.status(400).json({ error: 'user_id required' });
    const { data: profile } = await supabase.from('cheese_profiles').select('subscription_active, subscription_expires_at').eq('id', user_id).single();
    const active = profile?.subscription_active === true;
    const expiresAt = profile?.subscription_expires_at || null;
    res.json({ active, expiresAt });
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`Cheese backend running on port ${PORT}`));
