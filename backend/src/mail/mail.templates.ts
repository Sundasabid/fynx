import { MailMessage } from './mail.service';

/**
 * The two messages Fynx sends.
 *
 * Plain text and HTML, both, because a mail client that shows only text is
 * still common enough and a link nobody can click is a dead end. The HTML is
 * deliberately plain: a table-based template would survive Outlook better,
 * but these two messages are a sentence and a link, and inline styles on a
 * paragraph render everywhere.
 *
 * Neither message names anything about the account beyond the link. A
 * verification mail that quotes a balance is one that leaks it to whoever
 * reads a forwarded copy.
 */

export function verificationMail(to: string, link: string): MailMessage {
  return {
    to,
    link,
    subject: 'Confirm your email address',
    text: [
      'Welcome to Fynx.',
      '',
      'Confirm your email address to finish setting up your account:',
      link,
      '',
      'The link works once and expires in 24 hours.',
      "If you didn't create a Fynx account, ignore this message.",
    ].join('\n'),
    html: wrap([
      '<p>Welcome to Fynx.</p>',
      '<p>Confirm your email address to finish setting up your account:</p>',
      button(link, 'Confirm my email'),
      '<p style="color:#666;font-size:13px">The link works once and expires'
        + ' in 24 hours. If you didn\u2019t create a Fynx account, ignore this'
        + ' message.</p>',
    ]),
  };
}

export function passwordResetMail(to: string, link: string): MailMessage {
  return {
    to,
    link,
    subject: 'Reset your Fynx password',
    text: [
      'Someone asked to reset the password for this Fynx account.',
      '',
      'If it was you, set a new one here:',
      link,
      '',
      'The link works once and expires in 24 hours.',
      "If it wasn't you, ignore this message — your password hasn't changed.",
    ].join('\n'),
    html: wrap([
      '<p>Someone asked to reset the password for this Fynx account.</p>',
      '<p>If it was you, set a new one here:</p>',
      button(link, 'Set a new password'),
      '<p style="color:#666;font-size:13px">The link works once and expires'
        + ' in 24 hours. If it wasn\u2019t you, ignore this message \u2014 your'
        + ' password hasn\u2019t changed.</p>',
    ]),
  };
}

function button(link: string, label: string): string {
  // The URL also appears as text below, because a client that strips the
  // anchor still leaves something a person can copy.
  return [
    `<p><a href="${escapeHtml(link)}" style="display:inline-block;`,
    'padding:12px 20px;background:#111;color:#fff;text-decoration:none;',
    `border-radius:8px">${label}</a></p>`,
    `<p style="font-size:13px;word-break:break-all">${escapeHtml(link)}</p>`,
  ].join('');
}

function wrap(body: string[]): string {
  return [
    '<div style="font-family:system-ui,-apple-system,Segoe UI,sans-serif;',
    'font-size:15px;line-height:1.5;color:#111;max-width:480px">',
    ...body,
    '</div>',
  ].join('');
}

/**
 * The link is built from `PUBLIC_APP_URL` and a token this server generated,
 * so it holds nothing a user supplied — but it is still escaped, because the
 * day someone puts an email address or a name in one of these messages, the
 * escaping needs to already be here rather than be remembered.
 */
function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}
