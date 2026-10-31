import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

Deno.serve(async (request: Request) => {
  if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 })
  const authorization = request.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) return new Response('Unauthorized', { status: 401 })
  const url = Deno.env.get('SUPABASE_URL')
  const publishableKey = Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
  const adminKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!url || !publishableKey || !adminKey) return new Response('Server is not configured', { status: 500 })

  const userClient = createClient(url, publishableKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false } })
  const { data, error } = await userClient.auth.getUser()
  if (error || !data.user) return new Response('Unauthorized', { status: 401 })

  await userClient.auth.signOut({ scope: 'global' })

  const adminClient = createClient(url, adminKey, { auth: { persistSession: false, autoRefreshToken: false } })
  const deletion = await adminClient.auth.admin.deleteUser(data.user.id)
  if (deletion.error) return Response.json({ error: 'Could not delete account' }, { status: 500 })
  return new Response(null, { status: 204 })
})
