# quizpro-hu
Static website for QUIZPRO.hu

## Supabase account setup

The account system uses Supabase Auth with a nickname-derived internal address; players do not need to provide an email address. Before publishing the account-enabled page:

1. In Supabase SQL Editor, run `supabase/migrations/20270102_accounts.sql`. This preserves existing leaderboard rows as legacy, unowned results. New account results are linked to the account and are removed when that account is deleted.
2. In Authentication settings, enable the Email provider and disable email confirmation. The generated addresses use the reserved `.invalid` domain and cannot receive email.
3. Keep the PIN at six digits only if you accept that it is weaker than a longer password. Supabase Auth stores credentials, enforces its authentication rate limits, and the app never reads or displays the PIN. There is no PIN recovery. Account deletion requires the correct PIN.
4. New accounts can view the leaderboard and add their own scores. The account deletion RPC removes the authenticated user; foreign-key cascades remove that account's profile and scores.

Do not publish the updated page before the SQL migration and Auth setting are applied; account creation and leaderboard access will not work until then.
