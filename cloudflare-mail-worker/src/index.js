export default {
  async email(message, env, ctx) {
    const raw = await new Response(message.raw).text();
    const res = await fetch("https://festivalbuddy.live/api/mail/inbound", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-mail-webhook-secret": env.MAIL_WEBHOOK_SECRET || "",
      },
      body: JSON.stringify({
        from: message.from,
        to: message.to,
        raw,
      }),
    });
    if (!res.ok) {
      const errText = await res.text().catch(() => "");
      message.setReject(
        `Could not deliver to Festival Buddy WebMail (${res.status}): ${errText}`
      );
      return;
    }
    // Optional backup copy to verified destination inbox
    try {
      await message.forward("maruf.ahmed@student.fontys.nl");
    } catch (_) {}
  },
};
