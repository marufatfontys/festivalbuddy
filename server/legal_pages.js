// Responsive standalone HTML pages for /privacy, /terms, and /organizer-terms

function renderPage({ activeTab, title, version, lastUpdated, bodyHtml }) {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${title} | Festival Buddy</title>
  <style>
    :root {
      --bg: #0c0a1d;
      --card: #15122b;
      --border: #2c2652;
      --text: #f3f0fa;
      --muted: #b6aed0;
      --cyan: #22d3ee;
      --magenta: #ec4899;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.65;
      padding: 24px 16px 64px;
    }
    .wrap {
      max-width: 820px;
      margin: 0 auto;
    }
    .nav {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      margin-bottom: 22px;
      align-items: center;
      justify-content: space-between;
    }
    .brand {
      font-weight: 800;
      letter-spacing: 0.06em;
      color: var(--cyan);
      text-decoration: none;
      font-size: 1.05rem;
    }
    .tabs {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }
    .tab {
      text-decoration: none;
      color: var(--muted);
      border: 1px solid var(--border);
      background: var(--card);
      padding: 7px 14px;
      border-radius: 999px;
      font-size: 0.88rem;
      font-weight: 600;
    }
    .tab.active {
      color: #090716;
      background: var(--cyan);
      border-color: var(--cyan);
    }
    .card {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 28px 26px;
      box-shadow: 0 14px 40px rgba(0, 0, 0, 0.35);
    }
    h1 {
      margin: 0 0 6px;
      font-size: 1.75rem;
      color: #ffffff;
    }
    .meta {
      color: var(--muted);
      font-size: 0.9rem;
      margin-bottom: 22px;
      padding-bottom: 16px;
      border-bottom: 1px solid var(--border);
    }
    h2 {
      margin: 24px 0 8px;
      font-size: 1.15rem;
      color: var(--cyan);
    }
    h3 {
      margin: 16px 0 6px;
      font-size: 1rem;
      color: var(--magenta);
    }
    p { margin: 0 0 12px; color: #e6e1f4; }
    ul { margin: 0 0 14px 20px; padding: 0; }
    li { margin-bottom: 6px; color: #e6e1f4; }
    table {
      width: 100%;
      border-collapse: collapse;
      margin: 12px 0 18px;
      font-size: 0.92rem;
    }
    th, td {
      border: 1px solid var(--border);
      padding: 10px 12px;
      text-align: left;
      vertical-align: top;
    }
    th {
      background: rgba(34, 211, 238, 0.14);
      color: var(--cyan);
      font-weight: 700;
    }
    a { color: var(--cyan); }
    .footer {
      margin-top: 24px;
      text-align: center;
      color: var(--muted);
      font-size: 0.85rem;
    }
  </style>
</head>
<body>
  <div class="wrap">
    <div class="nav">
      <a class="brand" href="/app">FESTIVAL BUDDY</a>
      <div class="tabs">
        <a class="tab ${activeTab === 'privacy' ? 'active' : ''}" href="/privacy">Privacy Notice</a>
        <a class="tab ${activeTab === 'terms' ? 'active' : ''}" href="/terms">Visitor Terms</a>
        <a class="tab ${activeTab === 'organizer-terms' ? 'active' : ''}" href="/organizer-terms">Organizer Terms</a>
      </div>
    </div>
    <div class="card">
      <h1>${title}</h1>
      <div class="meta">Last updated: ${lastUpdated} &bull; Policy Version: ${version}</div>
      ${bodyHtml}
    </div>
    <div class="footer">
      Festival Buddy &bull; Educational Prototype (Fontys ICT) &bull; Contact: <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a>
    </div>
  </div>
</body>
</html>`;
}

const PRIVACY_HTML = renderPage({
  activeTab: 'privacy',
  title: 'Privacy Notice — Festival Buddy',
  version: '2026-11-22',
  lastUpdated: '22 November 2026',
  bodyHtml: `
<h2>1. About Festival Buddy</h2>
<p>Festival Buddy is a student-developed prototype created as part of a Fontys University of Applied Sciences project. The application helps <strong>visitors</strong> discover festivals through features such as event information, maps, travel guidance, facilities, sustainability information, personalised recommendations and saved events.</p>
<p>Festival Buddy also supports <strong>festival organisers</strong>. Organisers can create an organiser account, submit festival information, apply for approval and publish festival details after approval by an administrator.</p>
<p>This prototype is intended for educational purposes, demonstrations, testing and assessment. Festival Buddy does not process real ticket purchases, payments or financial transactions.</p>
<p>Visitors may browse festival information without creating an account. Certain visitor features, such as saving festivals or receiving recommendations, require registration and sign-in. Organisers must register and sign in to submit or manage festival information.</p>

<h2>2. Who Is Responsible for Your Information?</h2>
<p>Festival Buddy is developed and maintained by the student project team.</p>
<p><strong>Contact email:</strong> <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a></p>
<p>If you have questions about privacy or wish to exercise your privacy rights, please contact us using the email address above. This applies to both visitors and organisers.</p>

<h2>3. What Information Does the Prototype Use?</h2>
<p>Depending on whether you use Festival Buddy as a visitor or organiser, the prototype may process the following information.</p>
<h3>Visitor information</h3>
<table>
  <thead><tr><th>Information type</th><th>Examples</th></tr></thead>
  <tbody>
    <tr><td>Account information</td><td>Email address, display name or username, visitor role</td></tr>
    <tr><td>Authentication information</td><td>Password hash, email verification requests, password-reset requests, login session information</td></tr>
    <tr><td>Security and logging information</td><td>Login attempts, login date and time, successful or failed login results, failed login counters, temporary account-lockout information</td></tr>
    <tr><td>Festival and profile data</td><td>Saved festivals, personalised recommendations, saved event preferences</td></tr>
    <tr><td>Optional location information</td><td>Device location, saved tent, car or bicycle location pins, if permission is granted</td></tr>
  </tbody>
</table>
<h3>Organiser information</h3>
<table>
  <thead><tr><th>Information type</th><th>Examples</th></tr></thead>
  <tbody>
    <tr><td>Account information</td><td>Email address, name, username, organiser role</td></tr>
    <tr><td>Authentication information</td><td>Password hash, email verification requests, password-reset requests, login session information</td></tr>
    <tr><td>Security and logging information</td><td>Login attempts, login date and time, successful or failed login results, failed login counters, temporary account-lockout information</td></tr>
    <tr><td>Organiser application information</td><td>Company name, KvK number, VAT number, phone number, business address, government identification type and number</td></tr>
    <tr><td>Festival information</td><td>Festival name, description, dates, location, transport information, sustainability information, images and other event details</td></tr>
    <tr><td>Approval information</td><td>Application status, approval or rejection status, approval date</td></tr>
  </tbody>
</table>
<p><strong>Important notice:</strong> Please use only demonstration accounts and test information while using this prototype. Do not enter passwords that are used for any real-world accounts. Organisers should also avoid submitting real business, identification or company information unless it is necessary for testing.</p>

<h2>4. How Information Is Stored</h2>
<h3>Passwords and security codes</h3>
<p>Passwords are never stored in plain text. Festival Buddy uses the Argon2id password-hashing algorithm with automatic salting before credentials are stored in the database. Email verification codes and password-reset codes are stored only as SHA-256 hashes. This prevents recovery of the original code values from the database.</p>
<h3>Account, organiser and festival records</h3>
<p>Visitor profiles, organiser applications, festival information and announcements are stored in a SQLite database during development. Organiser application information is stored separately while it is awaiting approval. Once approved, the organiser record is moved to the approved organiser database. Festival submissions are also stored separately until they are approved by an administrator.</p>
<h3>Session and security data</h3>
<p>Active login sessions are managed using secure HTTP-only session cookies. Failed login attempts and temporary account-lockout timestamps are stored to protect both visitor and organiser accounts against brute-force attacks.</p>
<h3>Local device storage</h3>
<p>Certain visitor preferences are stored only on the user's device using Flutter SharedPreferences, including:</p>
<ul>
  <li>High-contrast night mode settings.</li>
  <li>Personal app preferences.</li>
  <li>Saved tent, car or bicycle location pins.</li>
</ul>
<p>These items are not continuously uploaded to or tracked by the system.</p>
<h3>Data transmission security</h3>
<p>When deployed, communication between the application and server is protected using HTTPS/TLS encryption. During local development and testing, communication may use HTTP on localhost because these environments are not publicly accessible.</p>

<h2>5. Legal Basis for Processing Personal Information</h2>
<p>Under Article 6(1) of the General Data Protection Regulation (GDPR), Festival Buddy processes information on the following legal bases:</p>
<h3>Consent — Article 6(1)(a)</h3>
<p>Processing is based on consent when you: create a visitor or organiser test account, accept the Terms and Privacy Policy, verify your email address, enable optional location-based features, or submit organiser or festival information. You may withdraw consent by discontinuing use of those features or requesting deletion of your information.</p>
<h3>Performance of requested services — Article 6(1)(b)</h3>
<p>Processing is necessary to provide requested prototype functionality, including visitor and organiser authentication, email verification, password-reset functionality, festival saving and recommendation features, organiser application and approval workflows, and festival publication and management.</p>
<h3>Legitimate interests — Article 6(1)(f)</h3>
<p>Festival Buddy processes limited information to maintain system security and reliability, including login monitoring, brute-force attack prevention, temporary account lockouts, security logging, and debugging and troubleshooting during testing.</p>

<h2>6. Who Can Access the Information?</h2>
<p>Access to information is limited to authorised individuals involved in the project. This may include:</p>
<ul>
  <li>Project team members performing testing and maintenance.</li>
  <li>Teachers and assessors reviewing project demonstrations, reports or evidence.</li>
  <li>Administrators reviewing organiser applications and festival submissions.</li>
</ul>
<p>Information is not sold, rented or shared with third parties for marketing purposes. Organiser application information, including business and identification details, is accessible only to authorised project members and administrators who need to review and approve organiser accounts.</p>

<h2>7. How Long Information Is Kept</h2>
<table>
  <thead><tr><th>Information type</th><th>Retention period</th></tr></thead>
  <tbody>
    <tr><td>Email verification and password-reset codes</td><td>Automatically expire after 10 minutes</td></tr>
    <tr><td>Login sessions</td><td>Expire after approximately 15 to 30 minutes of inactivity, or immediately after logout</td></tr>
    <tr><td>Security and lockout data</td><td>Retained for 15 minutes</td></tr>
    <tr><td>Visitor test accounts and festival data</td><td>Retained only for project development, testing and academic assessment</td></tr>
    <tr><td>Organiser applications</td><td>Retained until approved, rejected or deleted</td></tr>
    <tr><td>Approved organiser records</td><td>Retained for the duration of the project unless deletion is requested</td></tr>
    <tr><td>Festival submissions</td><td>Retained until approved, rejected or deleted</td></tr>
    <tr><td>Device-stored information</td><td>Remains on the user's device until app storage is cleared, the user logs out or the app is uninstalled</td></tr>
    <tr><td>Backup data</td><td>Where cloud-hosted services are used, automated backups may be retained for up to 30 days before automatic removal</td></tr>
  </tbody>
</table>
<p>After the project concludes, databases will be deleted or wiped unless retention is required for assessment purposes. Visitors and organisers may request earlier deletion by contacting: <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a></p>

<h2>8. Your Privacy Rights</h2>
<p>Where applicable under data protection law, visitors and organisers may request:</p>
<ul>
  <li>Access to their personal information.</li>
  <li>Correction of inaccurate information.</li>
  <li>Deletion of their information.</li>
  <li>Restriction of processing.</li>
  <li>Objection to certain processing activities.</li>
</ul>
<p>Requests can be submitted to: <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a>. Organisers may also request removal of their organiser application or festival submission. If an organiser account is deleted, associated festival submissions may also be removed where technically possible.</p>

<h2>9. Changes to This Privacy Notice</h2>
<p>This Privacy Notice may be updated as the Festival Buddy prototype develops and new features are added. When changes occur:</p>
<ul>
  <li>The "Last Updated" date will be revised.</li>
  <li>The policy version recorded during sign-up may be incremented.</li>
  <li>Visitors and organisers may be asked to review and accept the updated Terms and Privacy Policy.</li>
</ul>
`,
});

const VISITOR_TERMS_HTML = renderPage({
  activeTab: 'terms',
  title: 'Festival Buddy — Terms and Conditions',
  version: '2026-11-22',
  lastUpdated: '22 November 2026',
  bodyHtml: `
<h2>1. Introduction</h2>
<p>Festival Buddy is an educational project developed by a student team at Fontys. Festival Buddy brings festival information together in one place. It allows users to explore festivals, view event details and facilities, compare transport options, and discover sustainability information and festival recommendations. The current version is a student prototype intended for demonstrations and user testing. It is not a live commercial platform, ticket seller, or festival organizer.</p>
<p>These Terms explain the conditions for using the prototype. Please read them before participating in testing. If you do not agree with these Terms, do not use the prototype.</p>

<h2>2. Our Services</h2>
<p>Festival Buddy demonstrates features that may include:</p>
<ul>
  <li>Browsing, searching, and filtering sample festivals.</li>
  <li>Viewing festival dates, locations, maps, and facilities.</li>
  <li>Exploring travel, parking, and public transport information.</li>
  <li>Viewing sustainability initiatives and an Eco-Score.</li>
  <li>Receiving festival recommendations.</li>
  <li>Using demonstration accounts, login, and password-reset screens.</li>
  <li>Exploring sample organizer and administrator functions.</li>
</ul>
<p>Some features are simulated, incomplete, or unavailable. A feature shown on a screen does not necessarily perform real action. The prototype is provided without a usage fee. It does not accept payments or complete real bookings.</p>

<h2>3. Accounts and Account Security</h2>
<p>You may browse sample festival information without creating an account. Certain demonstration features may require a login. During demonstration, you must:</p>
<ul>
  <li>Use a username/email.</li>
  <li>Avoid entering passwords used for real accounts.</li>
  <li>Avoid entering payment details, identity documents, or sensitive personal information.</li>
  <li>Use only test accounts assigned to you or approved for shared demonstration use.</li>
  <li>Report suspected unauthorized access or security problems to the project team.</li>
  <li>Do not impersonate a real person or use another participant's personal information.</li>
</ul>
<p>A successful login demonstrates the prototype's login behavior.</p>

<h2>4. Acceptable Use</h2>
<p>You must use Festival Buddy respectfully and only for its intended demonstration and testing purposes. You must not:</p>
<ul>
  <li>Use the prototype for unlawful, fraud, threatening, discriminatory, or abusive activities.</li>
  <li>Attempt to access information or functions without permission.</li>
  <li>Request, collect, or disclose another person's passwords or personal information without authorization.</li>
  <li>Upload malicious code or damage, overload, or disrupt the prototype.</li>
  <li>Submit misleading festival information or false environmental claims.</li>
  <li>Present demonstration tickets, accounts, or listings as genuine.</li>
  <li>Upload material that impersonates another person's privacy, copyright, or other rights.</li>
</ul>

<h2>5. Festival Information and External Services</h2>
<p>Festival information displayed in the prototype may be fictional, incomplete, outdated, or included only to demonstrate a feature. Before making real attendance or travel arrangements, check out information with the festival organizer or relevant transport provider. Do not rely on the prototype to confirm entry requirements, accessibility arrangements, transport schedules, or the availability of facilities. Maps and travel information are illustrative and are not substitutes for official directions or live navigation.</p>
<p>Festival Buddy provides a fictional emergency service. At a real event, follow official safety instructions and seek help from event staff or the appropriate emergency services.</p>

<h2>6. Sustainability Information and Eco-Scores</h2>
<p>Festival Buddy uses sustainability information to demonstrate how users could compare selected environmental initiatives, such as recycling facilities, reusable cups, drinking-water points, and transport options. The Eco-Score is an illustrative comparison based on the information available in the prototype. It is not an independent environmental certification, a complete environmental impact assessment, or a guarantee of a festival's sustainability. Users are encouraged to report information they believe is incorrect or misleading.</p>

<h2>7. Festival Recommendations</h2>
<p>Festival recommendations are suggestions generated from sample festival information and, where implemented, selected user preferences. <strong>Recommendations do not guarantee that an event will match your interests, meet your accessibility needs, or satisfy particular environmental expectations. You remain responsible for checking the relevant event information before making real-world decisions.</strong></p>

<h2>8. Tickets, Payments, and Organizer Functions</h2>
<p>Festival Buddy does not sell valid tickets, process payments, confirm reservations, or enter into agreements on behalf of festival organisers. Any ticket, checkout, QR-code, organiser-publishing, or administrator screen is included for demonstration purposes only. Completing a simulated action does not:</p>
<ul>
  <li>Purchase a ticket or grant access to an event.</li>
  <li>Reserve a place or create a booking.</li>
  <li>Publish a live festival listing.</li>
  <li>Verify an organiser's identity or environmental claims.</li>
  <li>Establish a partnership with a festival organiser.</li>
</ul>
<p>Do not enter real payment information into the prototype.</p>

<h2>9. Submitted Content and Feedback</h2>
<p>Where the prototype allows reports, sample listings, or other submissions, provide only material you have permission to share. Use fictional information where possible and do not include unnecessary personal information. You retain any rights you hold in your own submitted material. By submitting material for testing, you allow the project team to use and display it only as reasonably necessary to operate, test, assess, and improve the prototype, subject to the Privacy Notice and applicable rights. The team may remove submitted material that is unlawful, inappropriate, misleading, or outside the agreed testing scope. Feedback is voluntary.</p>

<h2>10. Privacy</h2>
<p>The separate <a href="/privacy">Privacy Notice</a> explains what personal information the prototype processes, why it is used, where it is stored, how long it is retained, and how to contact the responsible party. Please read that notice before entering information into the prototype.</p>

<h2>11. Intellectual Property</h2>
<p>Using Festival Buddy does not transfer ownership of the prototype, its code, designs, branding, documentation, or third-party materials to you. Rights in these materials remain with their respective owners and are subject to any applicable licences or educational agreements.</p>

<h2>12. Availability and Limitations</h2>
<p>Festival Buddy is provided on an "as available" basis for educational testing. The prototype may contain errors, experience interruptions, or loss of demonstration data. The team does not promise uninterrupted availability, complete accuracy, or production-level security.</p>

<h2>13. Suspension and End of Testing</h2>
<p>The project team may restrict or end access where reasonably necessary to address misuse or suspected security issues, protect participants or project information, perform maintenance or reset the demonstration, or complete/close the educational project. You may stop using the prototype at any time.</p>

<h2>14. Changes to the Prototype and These Terms</h2>
<p>The prototype may change during development. We will update these Terms when necessary and show the latest revision date. Significant changes affecting testing conditions or user responsibilities will be brought to participants' attention before further testing.</p>

<h2>15. Applicable Law and Disputes</h2>
<p>These Terms are intended to be governed by Dutch law, without removing any mandatory protections that apply to a user. If a concern or disagreement arises, please contact the project team first so that we can try to resolve it.</p>

<h2>16. Contact</h2>
<p>Festival Buddy Project Team &mdash; Email: <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a></p>
`,
});

const ORGANIZER_TERMS_HTML = renderPage({
  activeTab: 'organizer-terms',
  title: 'Festival Buddy — Terms and Conditions for Organizers',
  version: '2026-12-06',
  lastUpdated: '6 December 2026',
  bodyHtml: `
<h2>1. Introduction</h2>
<p>Festival Buddy is an educational project created by a student team at Fontys. The organiser part of the prototype shows how a festival organiser could publish and manage festival information on the platform. It is made for demonstrations, user testing, and learning. It is not a live commercial platform, a ticket seller, or a festival organiser. It does not create a business relationship between you and the project team, Fontys, or any festival organiser.</p>

<h2>2. Organiser Functions</h2>
<p>The organiser part of the prototype may include features such as:</p>
<ul>
  <li>Registering a sample organiser account.</li>
  <li>Submitting a festival listing with details such as the festival name, dates, location, description, and banner image.</li>
  <li>Adding information about facilities, transport options, and sustainability commitments.</li>
  <li>Having a listing reviewed, approved, edited, or rejected by an administrator.</li>
  <li>Viewing demonstration tickets and using a demonstration QR-code check-in screen.</li>
</ul>
<p>Some features are simulated, incomplete, or unavailable. The prototype is provided without a usage fee. It does not accept payments, sell tickets, or complete real bookings.</p>

<h2>3. Organiser Accounts and Account Security</h2>
<p>Organiser accounts are demonstration accounts. A new organiser registration is placed in a pending state and must be approved by an administrator before organiser functions become available. Approval is part of the demonstration and does not verify your identity, your organisation, or the information you provide. During the demonstration, you must:</p>
<ul>
  <li>Use a test or fictional organisation name and a test email address wherever possible.</li>
  <li>Avoid entering passwords that you use for real accounts.</li>
  <li>Avoid entering real identity documents, government ID numbers, bank details, payment details, or other sensitive personal information. Where a form asks for a company or identification number, use a fictional value unless the project team has agreed otherwise for your test.</li>
  <li>Keep your login details private and do not share your account with others.</li>
  <li>Report suspected unauthorised access or security problems to the project team.</li>
  <li>Do not impersonate another person or organisation.</li>
</ul>

<h2>4. Listing Information and Accuracy</h2>
<p>You are responsible for the content you submit. When you submit a festival listing, you confirm that:</p>
<ul>
  <li>You have the right and permission to share the information, text, images, and logos you provide.</li>
  <li>The information is accurate and not misleading. If you submit fictional or sample information for testing, you should say so or use clearly fictional names.</li>
  <li>Dates, locations, prices, capacity, and transport information are not presented as official unless they genuinely are.</li>
  <li>The listing does not contain unlawful, discriminatory, abusive, or inappropriate content.</li>
</ul>
<p>Listings are not published as real festivals. The project team and administrators may edit, reject, or remove any listing at any time, including to correct errors or remove misleading content.</p>

<h2>5. Sustainability Claims and Eco-Scores</h2>
<p>Festival Buddy encourages organisers to take responsibility for the environment and visitors, for example through providing free drinking water, first aid and quiet areas, reusable cups, recycling facilities, renewable energy, bicycle parking, and public transport options. If you tick or describe a sustainability commitment in a listing, you confirm that it is true and that your festival intends to deliver it. You must not make false, exaggerated, or unsupported environmental claims. The Eco-Score is an illustrative comparison and not an independent environmental certification.</p>

<h2>6. Tickets, Payments, and Check-In</h2>
<p>Festival Buddy does not sell valid tickets, process payments, confirm reservations, or enter into agreements on behalf of festival organisers. Completing a simulated action does not create a valid ticket, reserve a place, publish a live festival listing, verify your identity/claims, or establish a partnership with Festival Buddy or Fontys. Do not enter real payment information.</p>

<h2>7. Organiser Responsibilities</h2>
<p>In a real deployment, organisers would remain fully responsible for their own events. In this prototype, you agree not to rely on Festival Buddy to meet legal, safety, licensing, insurance, accessibility, or environmental obligations for any real event, not to advertise or sell real events as officially listed, to keep your own copies of needed information, and to follow project team instructions during testing.</p>

<h2>8. Acceptable Use</h2>
<p>You must use the organiser functions respectfully and only for demonstration and testing purposes. You must not use the prototype for unlawful, fraudulent, threatening, discriminatory, or abusive activities; attempt unauthorised access; collect others' passwords or personal info; upload malicious code; submit misleading festival or environmental claims; or infringe others' rights.</p>

<h2>9. Submitted Content and Feedback</h2>
<p>You keep any rights you hold in the content you submit, such as text, images, and logos. By submitting material for testing, you allow the project team to use and display it only as reasonably necessary to operate, test, assess, and improve the prototype, subject to the Privacy Notice and applicable rights.</p>

<h2>10. Privacy</h2>
<p>The separate <a href="/privacy">Privacy Notice</a> explains what personal and organizational information the prototype processes, why it is used, where it is stored, how long it is retained, and how to contact the responsible party.</p>

<h2>11. Intellectual Property</h2>
<p>Using Festival Buddy does not transfer ownership of the prototype, its code, designs, branding, documentation, or third-party materials to you. You keep ownership of your own logos, names, and content.</p>

<h2>12. Availability and Limitations</h2>
<p>Festival Buddy is provided on an "as available" basis for educational testing. The prototype may contain errors, experience interruptions, or loss of demonstration data.</p>

<h2>13. Approval, Suspension, and End of Testing</h2>
<p>The project team may approve, reject, edit, suspend, or remove an organiser account or listing, or end access where reasonably necessary to address misuse/security issues, protect participants, perform maintenance, or conclude the project.</p>

<h2>14. Changes to the Prototype and These Terms</h2>
<p>The prototype may change during development. We will update these Terms when necessary and show the latest revision date. Where acceptance is required, participants will be asked to accept the revised Terms before continuing.</p>

<h2>15. Applicable Law and Disputes</h2>
<p>These Terms are intended to be governed by Dutch law, without removing any mandatory protections that apply to a user. Please contact the project team first to resolve any concern.</p>

<h2>16. Contact</h2>
<p>Festival Buddy Project Team &mdash; Email: <a href="mailto:support@festivalbuddy.live">support@festivalbuddy.live</a></p>
`,
});

module.exports = {
  PRIVACY_HTML,
  VISITOR_TERMS_HTML,
  ORGANIZER_TERMS_HTML,
};
