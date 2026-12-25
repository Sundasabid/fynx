/**
 * The one page template this server renders.
 *
 * No templating engine and no stylesheet: this is three paragraphs and
 * sometimes a password field, opened once from an email, and a dependency
 * plus a views directory to render it would be more to maintain than it is
 * worth.
 *
 * Everything interpolated goes through `escapeHtml`. The only value that ever
 * comes from a request is the token, which the server generated — but the
 * escaping is unconditional, so a later field that *is* user-supplied is safe
 * by default rather than by whoever adds it remembering.
 */
export function page(content: PageContent): string {
  return [
    '<!doctype html>',
    '<html lang="en"><head>',
    '<meta charset="utf-8">',
    // Without this the page renders at desktop width on a phone, which is
    // where almost every one of these links is opened.
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    // A password form must not be indexed or cached by a shared proxy.
    '<meta name="robots" content="noindex">',
    `<title>${escapeHtml(content.heading)} · Fynx</title>`,
    `<style>${STYLE}</style>`,
    '</head><body><main>',
    `<h1>${escapeHtml(content.heading)}</h1>`,
    `<p>${escapeHtml(content.body)}</p>`,
    content.form ? form(content.form) : '',
    '</main></body></html>',
  ].join('');
}

export interface PageContent {
  heading: string;
  body: string;
  /** The reset token, when this page should show the password form. */
  form?: string;
}

function form(token: string): string {
  return [
    '<form method="post" action="/reset-password">',
    `<input type="hidden" name="token" value="${escapeHtml(token)}">`,
    '<label for="password">New password</label>',
    // `new-password` asks the browser's password manager to offer a generated
    // one; `minlength` matches the server's rule so the field complains before
    // the round trip rather than after it.
    '<input id="password" name="password" type="password" required ',
    'minlength="10" autocomplete="new-password" autofocus>',
    '<button type="submit">Change my password</button>',
    '</form>',
  ].join('');
}

const STYLE = [
  'body{font-family:system-ui,-apple-system,Segoe UI,sans-serif;',
  'background:#f6f6f7;color:#111;margin:0;padding:24px;line-height:1.5}',
  'main{max-width:420px;margin:48px auto;background:#fff;padding:28px;',
  'border-radius:14px;box-shadow:0 1px 3px rgba(0,0,0,.08)}',
  'h1{font-size:20px;margin:0 0 12px}',
  'p{margin:0 0 20px;color:#444}',
  'label{display:block;font-size:14px;margin-bottom:6px}',
  'input{width:100%;box-sizing:border-box;padding:12px;font-size:16px;',
  'border:1px solid #ccc;border-radius:8px}',
  // 48px tall, per the app's own tap-target rule.
  'button{margin-top:16px;width:100%;min-height:48px;font-size:16px;',
  'background:#111;color:#fff;border:0;border-radius:8px;cursor:pointer}',
  '@media(prefers-color-scheme:dark){body{background:#111;color:#f3f3f3}',
  'main{background:#1c1c1e;box-shadow:none}p{color:#b9b9bd}',
  'input{background:#2c2c2e;color:#f3f3f3;border-color:#3a3a3c}',
  'button{background:#f3f3f3;color:#111}}',
].join('');

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}
