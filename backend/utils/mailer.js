// Emails go through Resend's HTTPS API: Railway blocks outbound SMTP
// (ports 25/465/587) below the Pro plan, so Gmail SMTP timed out there.
const SUPPORT_EMAIL = 'support@naabel.com';

async function sendEmail({ to, subject, text, html, replyTo }) {
  const key = process.env.RESEND_API_KEY;
  const from = process.env.MAIL_FROM;
  if (!key || !from) {
    throw new Error('Email is not configured. Set RESEND_API_KEY and MAIL_FROM in backend/.env');
  }
  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
    signal: AbortSignal.timeout(10000),
    body: JSON.stringify({ from, to: [].concat(to), subject, text, html, reply_to: replyTo }),
  });
  if (!res.ok) throw new Error(`Resend ${res.status}: ${(await res.text()).slice(0, 200)}`);
}

function sendOtpEmail(to, code) {
  return sendEmail({
    to,
    subject: 'Your ForgeRoom password reset code',
    text: `Your ForgeRoom password reset code is ${code}. It expires in 5 minutes. If you didn't request this, you can ignore this email.`,
    html: `
      <div style="font-family:Inter,Arial,sans-serif;max-width:480px;margin:0 auto;padding:32px;color:#101010;">
        <h2 style="margin:0 0 12px;font-family:'Playfair Display',Georgia,serif;color:#101010;">Reset your password</h2>
        <p style="color:#555;font-size:14px;line-height:1.5;">Use the code below to reset your ForgeRoom password. It expires in 5 minutes.</p>
        <div style="margin:24px 0;padding:18px;border-radius:12px;background:#FAF0E6;text-align:center;">
          <div style="font-family:'JetBrains Mono',monospace;font-size:32px;font-weight:700;letter-spacing:8px;color:#D18B43;">${code}</div>
        </div>
        <p style="color:#888;font-size:12px;line-height:1.5;">If you didn't request this, you can safely ignore this email.</p>
      </div>
    `,
  });
}

// In-app "Send us a message". Plain text only, so user input needs no HTML
// escaping; Reply-To lets support answer the user straight from the inbox.
function sendSupportEmail({ user, topic, message }) {
  return sendEmail({
    to: SUPPORT_EMAIL,
    replyTo: user.email,
    subject: `ForgeRoom support: ${topic}`,
    text: `From: ${user.name || '(no name)'} <${user.email}>\nUser ID: ${user._id}\nTopic: ${topic}\n\n${message}`,
  });
}

// A reply from the admin console to the user's support message. Plain text,
// quoting their message; Reply-To brings their answer to the support inbox.
function sendSupportReply({ to, topic, original, text }) {
  const quoted = String(original).split('\n').map((l) => `> ${l}`).join('\n');
  return sendEmail({
    to,
    replyTo: SUPPORT_EMAIL,
    subject: `Re: ForgeRoom support: ${topic}`,
    text: `${text}\n\nForgeRoom support\n\nYour message:\n${quoted}`,
  });
}

module.exports = { sendEmail, sendOtpEmail, sendSupportEmail, sendSupportReply, SUPPORT_EMAIL };
