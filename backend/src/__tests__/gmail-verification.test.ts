import { describe, expect, it } from 'vitest';
import { extractGmailVerification } from '../services/gmail-verification.service.js';

describe('Zero-Click Gmail Forwarding Verification Extractor', () => {
  it('extracts confirmation link and 9-digit confirmation code from Google forwarding email', () => {
    const sampleBody = `
user@gmail.com has requested to automatically forward mail to your email address u_8921@parse.yourdomain.com.
Confirmation code: 492817364

To allow user@gmail.com to automatically forward mail to your address, please click the link below to confirm the request:

https://mail-settings.google.com/mail/vf-%5BANGjdJ-8a9b0c1d2e3f4g5h%5D-9x8y7z

If you click the link and it appears to be broken, please copy and paste it into a new browser window.
    `;

    const result = extractGmailVerification({
      from: 'Gmail Team <forwarding-noreply@google.com>',
      subject: 'Gmail Forwarding Confirmation - Receive Mail from user@gmail.com',
      textBody: sampleBody,
    });

    expect(result.isGmailVerification).toBe(true);
    expect(result.confirmationCode).toBe('492817364');
    expect(result.confirmationLink).toBe(
      'https://mail-settings.google.com/mail/vf-%5BANGjdJ-8a9b0c1d2e3f4g5h%5D-9x8y7z'
    );
  });

  it('ignores normal bank emails', () => {
    const result = extractGmailVerification({
      from: 'alerts@cimbclicks.com.my',
      subject: 'Transaction Alert',
      textBody: 'RM50.00 spent at SHELL.',
    });

    expect(result.isGmailVerification).toBe(false);
    expect(result.confirmationCode).toBeNull();
    expect(result.confirmationLink).toBeNull();
  });
});
