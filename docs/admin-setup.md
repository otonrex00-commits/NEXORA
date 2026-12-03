# NEXORA administrator account setup

The administrator console uses a dedicated Supabase Auth account and a server-managed role grant. The app does not contain an administrator password.

## Login identity

- Username: `otonrex`
- Supabase Auth email alias: `otonrex@nexora-admin.invalid`
- Entry point: **Administrator access** on the sign-in screen.

The email alias is an internal sign-in identifier; it is not a mailbox. Create the Auth user manually in the NEXORA Supabase project with email confirmation disabled for this pre-provisioned account. Set its password through the Supabase Dashboard. Do not commit the password to GitHub, app code, migrations, or environment files.

## Grant administrator role

After creating the Auth user, copy its UUID from Authentication → Users. Run this SQL in the Supabase SQL Editor, replacing the UUID with the newly created user's ID:

```sql
insert into public.platform_admins (user_id, role, is_active)
values ('REPLACE_WITH_AUTH_USER_UUID', 'owner', true)
on conflict (user_id) do update
set role = 'owner', is_active = true;
```

Only a trusted project owner should perform this grant. The mobile app cannot insert or modify administrator role records.

## Security notes

- Rotate the temporary password supplied during setup before production use; use a unique password and enable MFA for the administrator account.
- Admin sign-in is separate from public registration. The backend checks the active administrator role after authentication.
- Admin tools are limited to moderation, support, restrictions, and audit history. They do not expose passwords, wallet balances or ledger controls, or private message contents.
- Restrictions are enforced by database triggers on content creation and editing. Account suspension blocks content actions; a full authentication lockout and platform-wide session revocation require a separate server-side auth enforcement workflow.
