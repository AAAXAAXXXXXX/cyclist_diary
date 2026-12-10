-- Firebase JWT без custom role отримує PostgreSQL роль anon.
-- Це НЕ анонімний доступ: кожна операція потребує перевіреного JWT
-- нашого Firebase-проєкту та папки, назва якої збігається з його sub.
BEGIN;
CREATE POLICY "diary_photos_read_own"
ON storage.objects FOR SELECT TO anon, authenticated
USING (
  bucket_id = 'diary-photos'
  AND auth.jwt()->>'iss' = 'https://securetoken.google.com/cyclist-diary-9a84d'
  AND auth.jwt()->>'aud' = 'cyclist-diary-9a84d'
  AND COALESCE(auth.jwt()->>'sub', '') <> ''
  AND (storage.foldername(name))[1] = auth.jwt()->>'sub'
);
CREATE POLICY "diary_photos_upload_own"
ON storage.objects FOR INSERT TO anon, authenticated
WITH CHECK (
  bucket_id = 'diary-photos'
  AND auth.jwt()->>'iss' = 'https://securetoken.google.com/cyclist-diary-9a84d'
  AND auth.jwt()->>'aud' = 'cyclist-diary-9a84d'
  AND COALESCE(auth.jwt()->>'sub', '') <> ''
  AND (storage.foldername(name))[1] = auth.jwt()->>'sub'
);
CREATE POLICY "diary_photos_delete_own"
ON storage.objects FOR DELETE TO anon, authenticated
USING (
  bucket_id = 'diary-photos'
  AND auth.jwt()->>'iss' = 'https://securetoken.google.com/cyclist-diary-9a84d'
  AND auth.jwt()->>'aud' = 'cyclist-diary-9a84d'
  AND COALESCE(auth.jwt()->>'sub', '') <> ''
  AND (storage.foldername(name))[1] = auth.jwt()->>'sub'
);
COMMIT;
