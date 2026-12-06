-- Permit the MIME types emitted by NEXORA chat voice notes and media attachments.
update storage.buckets
set allowed_mime_types = array[
  'image/jpeg',
  'image/png',
  'image/webp',
  'video/mp4',
  'video/quicktime',
  'video/webm',
  'audio/webm',
  'audio/mp4',
  'audio/aac'
]::text[]
where id = 'nexora-media';
