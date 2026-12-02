import { supabase } from './supabase';

function base64ToArrayBuffer(base64: string): ArrayBuffer {
  if (typeof globalThis.atob === 'function') {
    const binary = globalThis.atob(base64);
    const bytes = new Uint8Array(binary.length);
    for (let index = 0; index < binary.length; index += 1) {
      bytes[index] = binary.charCodeAt(index);
    }
    return bytes.buffer;
  }
  throw new Error('Base64 decoding is unavailable');
}

export type VerificationDocumentKind =
  | 'cin_front'
  | 'cin_back'
  | 'diploma'
  | 'certificate'
  | 'work_certificate'
  | 'portfolio'
  | 'other';

export async function uploadVerificationDocument(
  kind: VerificationDocumentKind,
  uri: string,
  base64?: string,
): Promise<string | null> {
  if (!supabase) return 'خدمة التحقق مازال ما واجداش.';

  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    return 'دخل لحسابك باش ترفع وثائق التحقق.';
  }

  let uploadBody: ArrayBuffer | Blob;
  let mimeType = 'image/jpeg';
  if (base64) {
    try {
      uploadBody = base64ToArrayBuffer(base64);
    } catch {
      return 'ما قدرناش نجهزو التصويرة للتصيفط.';
    }
  } else {
    const response = await fetch(uri);
    if (!response.ok) return 'ما قدرناش نقراو التصويرة.';
    const blob = await response.blob();
    mimeType = blob.type || 'image/jpeg';
    uploadBody = blob;
  }
  if (!['image/jpeg', 'image/png', 'image/webp'].includes(mimeType)) {
    return 'صيغة التصويرة ما مدعومَاش.';
  }

  const suffix = `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
  const storagePath = `${userData.user.id}/${kind}/${suffix}.jpg`;
  const bucket = supabase.storage.from('hrayfi-verification-documents');
  const upload = await bucket.upload(storagePath, uploadBody, {
    contentType: mimeType,
    upsert: false,
  });
  if (upload.error) return upload.error.message;

  const document = await supabase.from('hrayfi_verification_documents').insert({
    profile_id: userData.user.id,
    kind,
    storage_path: storagePath,
    mime_type: mimeType,
  });
  if (document.error) {
    const cleanup = await bucket.remove([storagePath]);
    if (cleanup.error) {
      return `${document.error.message} (تعذر حذف الملف اللي ترفع.)`;
    }
    return document.error.message;
  }

  return null;
}
