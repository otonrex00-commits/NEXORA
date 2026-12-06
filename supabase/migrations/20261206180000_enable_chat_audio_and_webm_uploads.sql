-- Permit the MIME types emitted by NEXORA chat voice notes and media attachments.
update storage.buckets
set allowed_mime_types = array[
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/gif',
  'image/heic',
  'image/heif',
  'video/mp4',
  'video/quicktime',
  'video/webm',
  'video/3gpp',
  'audio/webm',
  'audio/mp4',
  'audio/aac',
  'audio/wav'
]::text[]
where id = 'nexora-media';
