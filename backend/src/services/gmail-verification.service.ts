import { prisma } from '../db/prisma.js';

export interface GmailVerificationExtract {
  isGmailVerification: boolean;
  confirmationLink: string | null;
  confirmationCode: string | null;
}

const GMAIL_FORWARDING_SENDER = 'forwarding-noreply@google.com';
const GMAIL_VF_LINK_REGEX = /https:\/\/mail-settings\.google\.com\/mail\/vf-[^\s<>"')]+/i;
const GMAIL_CODE_LABELED_REGEX = /(?:confirmation\s+code|verification\s+code)\s*[:#-]?\s*(\d{9})\b/i;
const GMAIL_CODE_FALLBACK_REGEX = /\b(\d{9})\b/;

export function extractGmailVerification(params: {
  from: string;
  subject?: string;
  textBody?: string;
  htmlBody?: string;
}): GmailVerificationExtract {
  const fromLower = params.from.toLowerCase();
  const isSenderMatch = fromLower.includes(GMAIL_FORWARDING_SENDER);
  const combined = `${params.subject ?? ''}\n${params.textBody ?? ''}\n${params.htmlBody ?? ''}`;

  if (!isSenderMatch) {
    return {
      isGmailVerification: false,
      confirmationLink: null,
      confirmationCode: null,
    };
  }

  const linkMatch = combined.match(GMAIL_VF_LINK_REGEX);
  const codeMatch =
    combined.match(GMAIL_CODE_LABELED_REGEX) ?? combined.match(GMAIL_CODE_FALLBACK_REGEX);

  return {
    isGmailVerification: true,
    confirmationLink: linkMatch?.[0] ?? null,
    confirmationCode: codeMatch?.[1] ?? null,
  };
}

export type FetchLike = typeof fetch;

export async function handleGmailVerificationEmail(params: {
  userId: string;
  from: string;
  subject?: string;
  textBody?: string;
  htmlBody?: string;
  fetcher?: FetchLike;
}): Promise<{
  handled: boolean;
  autoConfirmed: boolean;
  confirmationCode: string | null;
}> {
  const extracted = extractGmailVerification(params);
  if (!extracted.isGmailVerification) {
    return { handled: false, autoConfirmed: false, confirmationCode: null };
  }

  let autoConfirmed = false;
  const doFetch = params.fetcher ?? fetch;

  if (extracted.confirmationLink) {
    try {
      // Gmail confirmation endpoints accept POST (confirm action) or GET
      const response = await doFetch(extracted.confirmationLink, {
        method: 'POST',
        headers: {
          'User-Agent': 'FinanceT-AutoVerifier/1.0',
        },
        redirect: 'follow',
      });
      autoConfirmed = response.ok;
    } catch {
      autoConfirmed = false;
    }
  }

  // Mark user's forwarding status as VERIFIED if auto-confirmed or link+code received
  await prisma.user.update({
    where: { id: params.userId },
    data: {
      forwardingVerified: autoConfirmed || Boolean(extracted.confirmationCode),
      forwardingConfirmationCode: extracted.confirmationCode,
    },
  });

  return {
    handled: true,
    autoConfirmed,
    confirmationCode: extracted.confirmationCode,
  };
}
