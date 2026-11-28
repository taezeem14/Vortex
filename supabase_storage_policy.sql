-- Run this once in Supabase Dashboard -> SQL Editor for project vrygxlpsqeoymlitvxbg
-- Enables public uploads/reads for the `vortex-media` bucket used by Vortex (Firebase Auth client)

insert into storage.buckets (id, name, public)
values ('vortex-media', 'vortex-media', true)
on conflict (id) do update set public = true;

drop policy if exists "Allow public read vortex-media" on storage.objects;
create policy "Allow public read vortex-media"
on storage.objects for select
using (bucket_id = 'vortex-media');

drop policy if exists "Allow public upload vortex-media" on storage.objects;
create policy "Allow public upload vortex-media"
on storage.objects for insert
with check (bucket_id = 'vortex-media');

drop policy if exists "Allow public update vortex-media" on storage.objects;
create policy "Allow public update vortex-media"
on storage.objects for update
using (bucket_id = 'vortex-media')
with check (bucket_id = 'vortex-media');
