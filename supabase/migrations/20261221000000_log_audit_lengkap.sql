-- Log audit lengkap: trigger untuk tabel keuangan/master yang belum tercatat,
-- pelaku diambil dari header x-actor-id (custom_users.id) yang dikirim frontend,
-- kolom password tidak pernah masuk log.
CREATE OR REPLACE FUNCTION public.log_all_changes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
declare
  v_entity_id uuid;
  v_actor text;
  v_lama jsonb;
  v_baru jsonb;
begin
  if TG_TABLE_NAME = 'log_transaksi' then
    if TG_OP = 'DELETE' then return OLD; else return NEW; end if;
  end if;

  -- Pelaku: header x-actor-id dari frontend (custom_users.id),
  -- cadangan auth.uid() bila suatu saat memakai Supabase Auth.
  begin
    v_actor := nullif(current_setting('request.headers', true)::jsonb ->> 'x-actor-id', '');
  exception when others then
    v_actor := null;
  end;
  if v_actor is null then
    begin v_actor := auth.uid()::text; exception when others then v_actor := null; end;
  end if;

  begin
    if TG_OP = 'INSERT' or TG_OP = 'UPDATE' then
      v_entity_id := NEW.entity_id;
    elsif TG_OP = 'DELETE' then
      v_entity_id := OLD.entity_id;
    end if;
  exception when others then
    v_entity_id := null;
  end;

  if TG_OP = 'INSERT' then
    v_baru := row_to_json(NEW)::jsonb - 'password';
    insert into public.log_transaksi (source_id, waktu, user_id, tabel, tipe, data_baru, entity_id)
    values (NEW.id::text, now(), v_actor, TG_TABLE_NAME, 'INSERT', v_baru, v_entity_id);
    return NEW;
  elsif TG_OP = 'UPDATE' then
    v_lama := row_to_json(OLD)::jsonb - 'password';
    v_baru := row_to_json(NEW)::jsonb - 'password';
    insert into public.log_transaksi (source_id, waktu, user_id, tabel, tipe, data_lama, data_baru, entity_id)
    values (NEW.id::text, now(), v_actor, TG_TABLE_NAME, 'UPDATE', v_lama, v_baru, v_entity_id);
    return NEW;
  elsif TG_OP = 'DELETE' then
    v_lama := row_to_json(OLD)::jsonb - 'password';
    insert into public.log_transaksi (source_id, waktu, user_id, tabel, tipe, data_lama, entity_id)
    values (OLD.id::text, now(), v_actor, TG_TABLE_NAME, 'DELETE', v_lama, v_entity_id);
    return OLD;
  end if;
  return null;
end;
$function$;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'journals','journal_details','premi_driver_potongan','kas_harian_detail',
    'jenis_potongan','accounts','account_mappings','kas_harian_akun_mapping',
    'kas_default_akun_entity','fiscal_periods','custom_users','user_entities',
    'custom_roles','role_permissions','driver_premi_rute'
  ] LOOP
    IF to_regclass('public.' || t) IS NOT NULL THEN
      EXECUTE format('DROP TRIGGER IF EXISTS log_all_changes_trigger ON public.%I', t);
      EXECUTE format(
        'CREATE TRIGGER log_all_changes_trigger AFTER INSERT OR UPDATE OR DELETE ON public.%I '
        'FOR EACH ROW EXECUTE FUNCTION public.log_all_changes()', t);
    END IF;
  END LOOP;
END $$;
