do $$
declare p record; roles_sql text; new_qual text; new_check text; policy_mode text; clauses text;
begin
  for p in
    select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
    from pg_policies
    where schemaname = 'public'
      and (
        coalesce(qual,'') ~* 'auth\.(uid|role|jwt)\s*\(\s*\)'
        or coalesce(with_check,'') ~* 'auth\.(uid|role|jwt)\s*\(\s*\)'
      )
  loop
    select string_agg(quote_ident(r), ', ') into roles_sql from unnest(p.roles) as r;
    new_qual := p.qual;
    new_check := p.with_check;
    if new_qual is not null then
      new_qual := regexp_replace(new_qual, 'auth\.(uid|role|jwt)\s*\(\s*\)', '(select auth.\1())', 'gi');
    end if;
    if new_check is not null then
      new_check := regexp_replace(new_check, 'auth\.(uid|role|jwt)\s*\(\s*\)', '(select auth.\1())', 'gi');
    end if;
    policy_mode := case when p.permissive = 'PERMISSIVE' then 'PERMISSIVE' else 'RESTRICTIVE' end;
    clauses := '';
    if new_qual is not null then clauses := clauses || format(' using (%s)', new_qual); end if;
    if new_check is not null then clauses := clauses || format(' with check (%s)', new_check); end if;
    execute format('drop policy %I on %I.%I', p.policyname, p.schemaname, p.tablename);
    execute format('create policy %I on %I.%I as %s for %s to %s%s',
      p.policyname, p.schemaname, p.tablename, policy_mode, p.cmd, roles_sql, clauses);
  end loop;
end $$;