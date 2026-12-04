# NEXORA administrator account setup

The administrator console uses a dedicated Supabase Auth account and a server-managed role grant. The app does not contain an administrator password.

## Login identity

- Username: `Autonre`
- Supabase Auth email alias: `otonrex@nexora-admin.invalid`
- Entry point: **Administrator access** on the sign-in screen.

The username shown in the app is `Autonre` (case-insensitive). The email alias is an internal sign-in identifier; it is not a mailbox. Create the Auth user manually in the NEXORA Supabase project with email confirmation disabled for this pre-provisioned account. Set its password through the Supabase Dashboard. Do not commit the password to GitHub, app code, migrations, or environment files.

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

- Rotate the temporary password supplied during setup before production use; use a unique password. MFA enrollment and AAL2 enforcement in the NEXORA admin sign-in flow are still a production prerequisite and are not yet enforced by the app.
- Admin sign-in is separate from public registration. The backend checks the active administrator role after authentication.
- Admin tools do not expose passwords, wallet balances or ledger controls, or private message contents. The message-removal service reads only a reported message's media path when it needs to remove an attachment; it never reads the message body.
- Role boundaries are enforced by database RLS, not just by hidden UI: \`owner\` and \`admin\` can access moderation, support and audit; \`moderator\` can access reports, restrictions and appeals; \`support\` can access support tickets and support conversations only.
- Moderators can review and dismiss reports, issue a user-facing warning notification, remove reported posts/comments/messages/Circles/Pages/videos, apply restrictions, review appeals and revoke restrictions.
- Support tickets now keep a two-way message history. Suspended users can submit a restriction appeal from the account-restricted screen and can continue to contact support.
- Content restrictions are enforced by database triggers on creation and edits. A suspension also activates a Supabase Auth ban for the restriction duration. The database applies restrictive RLS policies to protected application tables immediately, so an already-issued access token cannot continue using those protected tables. Support and appeal routes remain available. This does **not** revoke the already-issued JWT itself; it remains valid until its normal expiry. Wallet tables are deliberately outside the general suspension lockout and require their own provider/compliance controls.
