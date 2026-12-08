enum LegalDocType {
  privacyNotice,
  visitorTerms,
  organizerTerms,
}

class LegalSection {
  final String heading;
  final List<String> paragraphs;
  final List<String> bullets;
  final List<List<String>> tableRows; // First row is header when non-empty

  const LegalSection({
    required this.heading,
    this.paragraphs = const [],
    this.bullets = const [],
    this.tableRows = const [],
  });
}

class LegalDocument {
  final LegalDocType type;
  final String title;
  final String version;
  final String lastUpdated;
  final List<LegalSection> sections;

  const LegalDocument({
    required this.type,
    required this.title,
    required this.version,
    required this.lastUpdated,
    required this.sections,
  });
}

class LegalDocuments {
  static const String privacyVersion = '2026-11-22';
  static const String visitorTermsVersion = '2026-11-22';
  static const String organizerTermsVersion = '2026-12-06';

  static LegalDocument get(LegalDocType type) {
    switch (type) {
      case LegalDocType.privacyNotice:
        return privacyNotice;
      case LegalDocType.visitorTerms:
        return visitorTerms;
      case LegalDocType.organizerTerms:
        return organizerTerms;
    }
  }

  static const LegalDocument privacyNotice = LegalDocument(
    type: LegalDocType.privacyNotice,
    title: 'Privacy Notice — Festival Buddy',
    version: privacyVersion,
    lastUpdated: '22 November 2026',
    sections: [
      LegalSection(
        heading: '1. About Festival Buddy',
        paragraphs: [
          'Festival Buddy is a student-developed prototype created as part of a Fontys University of Applied Sciences project. The application helps visitors discover festivals through features such as event information, maps, travel guidance, facilities, sustainability information, personalised recommendations and saved events.',
          'Festival Buddy also supports festival organisers. Organisers can create an organiser account, submit festival information, apply for approval and publish festival details after approval by an administrator.',
          'This prototype is intended for educational purposes, demonstrations, testing and assessment. Festival Buddy does not process real ticket purchases, payments or financial transactions.',
          'Visitors may browse festival information without creating an account. Certain visitor features, such as saving festivals or receiving recommendations, require registration and sign-in. Organisers must register and sign in to submit or manage festival information.',
        ],
      ),
      LegalSection(
        heading: '2. Who Is Responsible for Your Information?',
        paragraphs: [
          'Festival Buddy is developed and maintained by the student project team.',
          'Contact email: support@festivalbuddy.live',
          'If you have questions about privacy or wish to exercise your privacy rights, please contact us using the email address above. This applies to both visitors and organisers.',
        ],
      ),
      LegalSection(
        heading: '3. What Information Does the Prototype Use?',
        paragraphs: [
          'Depending on whether you use Festival Buddy as a visitor or organiser, the prototype may process the following information.',
        ],
      ),
      LegalSection(
        heading: 'Visitor information',
        tableRows: [
          ['Information type', 'Examples'],
          ['Account information', 'Email address, display name or username, visitor role'],
          ['Authentication information', 'Password hash, email verification requests, password-reset requests, login session information'],
          ['Security and logging information', 'Login attempts, login date and time, successful or failed login results, failed login counters, temporary account-lockout information'],
          ['Festival and profile data', 'Saved festivals, personalised recommendations, saved event preferences'],
          ['Optional location information', 'Device location, saved tent, car or bicycle location pins, if permission is granted'],
        ],
      ),
      LegalSection(
        heading: 'Organiser information',
        tableRows: [
          ['Information type', 'Examples'],
          ['Account information', 'Email address, name, username, organiser role'],
          ['Authentication information', 'Password hash, email verification requests, password-reset requests, login session information'],
          ['Security and logging information', 'Login attempts, login date and time, successful or failed login results, failed login counters, temporary account-lockout information'],
          ['Organiser application information', 'Company name, KvK number, VAT number, phone number, business address, government identification type and number'],
          ['Festival information', 'Festival name, description, dates, location, transport information, sustainability information, images and other event details'],
          ['Approval information', 'Application status, approval or rejection status, approval date'],
        ],
        paragraphs: [
          'Important notice: Please use only demonstration accounts and test information while using this prototype. Do not enter passwords that are used for any real-world accounts. Organisers should also avoid submitting real business, identification or company information unless it is necessary for testing.',
        ],
      ),
      LegalSection(
        heading: '4. How Information Is Stored',
        paragraphs: [
          'Passwords and security codes: Passwords are never stored in plain text. Festival Buddy uses the Argon2id password-hashing algorithm with automatic salting before credentials are stored in the database. Email verification codes and password-reset codes are stored only as SHA-256 hashes. This prevents recovery of the original code values from the database.',
          'Account, organiser and festival records: Visitor profiles, organiser applications, festival information and announcements are stored in a SQLite database during development. Organiser application information is stored separately while it is awaiting approval. Once approved, the organiser record is moved to the approved organiser database. Festival submissions are also stored separately until they are approved by an administrator.',
          'Session and security data: Active login sessions are managed using secure HTTP-only session cookies. Failed login attempts and temporary account-lockout timestamps are stored to protect both visitor and organiser accounts against brute-force attacks.',
          'Local device storage: Certain visitor preferences are stored only on the user\'s device using Flutter SharedPreferences, including:',
        ],
        bullets: [
          'High-contrast night mode settings.',
          'Personal app preferences.',
          'Saved tent, car or bicycle location pins.',
        ],
      ),
      LegalSection(
        heading: 'Data transmission security',
        paragraphs: [
          'These items are not continuously uploaded to or tracked by the system.',
          'When deployed, communication between the application and server is protected using HTTPS/TLS encryption. During local development and testing, communication may use HTTP on localhost because these environments are not publicly accessible.',
        ],
      ),
      LegalSection(
        heading: '5. Legal Basis for Processing Personal Information',
        paragraphs: [
          'Under Article 6(1) of the General Data Protection Regulation (GDPR), Festival Buddy processes information on the following legal bases:',
          'Consent — Article 6(1)(a): Processing is based on consent when you create a visitor or organiser test account, accept the Terms and Privacy Policy, verify your email address, enable optional location-based features, or submit organiser or festival information. You may withdraw consent by discontinuing use of those features or requesting deletion of your information.',
          'Performance of requested services — Article 6(1)(b): Processing is necessary to provide requested prototype functionality, including visitor and organiser authentication, email verification, password-reset functionality, festival saving and recommendation features, organiser application and approval workflows, and festival publication and management.',
          'Legitimate interests — Article 6(1)(f): Festival Buddy processes limited information to maintain system security and reliability, including login monitoring, brute-force attack prevention, temporary account lockouts, security logging, and debugging and troubleshooting during testing.',
        ],
      ),
      LegalSection(
        heading: '6. Who Can Access the Information?',
        paragraphs: [
          'Access to information is limited to authorised individuals involved in the project. This may include:',
        ],
        bullets: [
          'Project team members performing testing and maintenance.',
          'Teachers and assessors reviewing project demonstrations, reports or evidence.',
          'Administrators reviewing organiser applications and festival submissions.',
        ],
      ),
      LegalSection(
        heading: '7. How Long Information Is Kept',
        paragraphs: [
          'Information is not sold, rented or shared with third parties for marketing purposes. Organiser application information, including business and identification details, is accessible only to authorised project members and administrators who need to review and approve organiser accounts.',
        ],
        tableRows: [
          ['Information type', 'Retention period'],
          ['Email verification and password-reset codes', 'Automatically expire after 10 minutes'],
          ['Login sessions', 'Expire after approximately 15 to 30 minutes of inactivity, or immediately after logout'],
          ['Security and lockout data', 'Retained for 15 minutes'],
          ['Visitor test accounts and festival data', 'Retained only for project development, testing and academic assessment'],
          ['Organiser applications', 'Retained until approved, rejected or deleted'],
          ['Approved organiser records', 'Retained for the duration of the project unless deletion is requested'],
          ['Festival submissions', 'Retained until approved, rejected or deleted'],
          ['Device-stored information', 'Remains on the user\'s device until app storage is cleared, the user logs out or the app is uninstalled'],
          ['Backup data', 'Where cloud-hosted services are used, automated backups may be retained for up to 30 days before automatic removal'],
        ],
      ),
      LegalSection(
        heading: '8. Your Privacy Rights',
        paragraphs: [
          'After the project concludes, databases will be deleted or wiped unless retention is required for assessment purposes. Visitors and organisers may request earlier deletion by contacting: support@festivalbuddy.live',
          'Where applicable under data protection law, visitors and organisers may request:',
        ],
        bullets: [
          'Access to their personal information.',
          'Correction of inaccurate information.',
          'Deletion of their information.',
          'Restriction of processing.',
          'Objection to certain processing activities.',
        ],
      ),
      LegalSection(
        heading: '9. Changes to This Privacy Notice',
        paragraphs: [
          'Requests can be submitted to: support@festivalbuddy.live. Organisers may also request removal of their organiser application or festival submission. If an organiser account is deleted, associated festival submissions may also be removed where technically possible.',
          'This Privacy Notice may be updated as the Festival Buddy prototype develops and new features are added. When changes occur:',
        ],
        bullets: [
          'The "Last Updated" date will be revised.',
          'The policy version recorded during sign-up may be incremented.',
          'Visitors and organisers may be asked to review and accept the updated Terms and Privacy Policy.',
        ],
      ),
    ],
  );

  static const LegalDocument visitorTerms = LegalDocument(
    type: LegalDocType.visitorTerms,
    title: 'Festival Buddy — Terms and Conditions',
    version: visitorTermsVersion,
    lastUpdated: '22 November 2026',
    sections: [
      LegalSection(
        heading: '1. Introduction',
        paragraphs: [
          'Festival Buddy is an educational project developed by a student team at Fontys. Festival Buddy brings festival information together in one place. It allows users to explore festivals, view event details and facilities, compare transport options, and discover sustainability information and festival recommendations. The current version is a student prototype intended for demonstrations and user testing. It is not a live commercial platform, ticket seller, or festival organizer.',
          'These Terms explain the conditions for using the prototype. Please read them before participating in testing. If you do not agree with these Terms, do not use the prototype.',
        ],
      ),
      LegalSection(
        heading: '2. Our Services',
        paragraphs: ['Festival Buddy demonstrates features that may include:'],
        bullets: [
          'Browsing, searching, and filtering sample festivals.',
          'Viewing festival dates, locations, maps, and facilities.',
          'Exploring travel, parking, and public transport information.',
          'Viewing sustainability initiatives and an Eco-Score.',
          'Receiving festival recommendations.',
          'Using demonstration accounts, login, and password-reset screens.',
          'Exploring sample organizer and administrator functions.',
        ],
      ),
      LegalSection(
        heading: 'Prototype Limitations',
        paragraphs: [
          'Some features are simulated, incomplete, or unavailable. A feature shown on a screen does not necessarily perform real action.',
          'The prototype is provided without a usage fee. It does not accept payments or complete real bookings.',
        ],
      ),
      LegalSection(
        heading: '3. Accounts and Account Security',
        paragraphs: [
          'You may browse sample festival information without creating an account. Certain demonstration features may require a login. During demonstration, you must:',
        ],
        bullets: [
          'Use a username/email.',
          'Avoid entering passwords used for real accounts.',
          'Avoid entering payment details, identity documents, or sensitive personal information.',
          'Use only test accounts assigned to you or approved for shared demonstration use.',
          'Report suspected unauthorized access or security problems to the project team.',
          'Do not impersonate a real person or use another participant\'s personal information.',
        ],
      ),
      LegalSection(
        heading: '4. Acceptable Use',
        paragraphs: [
          'A successful login demonstrates the prototype\'s login behavior. You must use Festival Buddy respectfully and only for its intended demonstration and testing purposes. You must not:',
        ],
        bullets: [
          'Use the prototype for unlawful, fraud, threatening, discriminatory, or abusive activities.',
          'Attempt to access information or functions without permission.',
          'Request, collect, or disclose another person\'s passwords or personal information without authorization.',
          'Upload malicious code or damage, overload, or disrupt the prototype.',
          'Submit misleading festival information or false environmental claims.',
          'Present demonstration tickets, accounts, or listings as genuine.',
          'Upload material that impersonates another person\'s privacy, copyright, or other rights.',
        ],
      ),
      LegalSection(
        heading: '5. Festival Information and External Services',
        paragraphs: [
          'Festival information displayed in the prototype may be fictional, incomplete, outdated, or included only to demonstrate a feature.',
          'Before making real attendance or travel arrangements, check out information with the festival organizer or relevant transport provider. Do not rely on the prototype to confirm entry requirements, accessibility arrangements, transport schedules, or the availability of facilities. Maps and travel information are illustrative and are not substitutes for official directions or live navigation.',
          'Festival Buddy provides a fictional emergency service. At a real event, follow official safety instructions and seek help from event staff or the appropriate emergency services.',
        ],
      ),
      LegalSection(
        heading: '6. Sustainability Information and Eco-Scores',
        paragraphs: [
          'Festival Buddy uses sustainability information to demonstrate how users could compare selected environmental initiatives, such as recycling facilities, reusable cups, drinking-water points, and transport options.',
          'The Eco-Score is an illustrative comparison based on the information available in the prototype. It is not an independent environmental certification, a complete environmental impact assessment, or a guarantee of a festival\'s sustainability.',
          'Users are encouraged to report information they believe is incorrect or misleading.',
        ],
      ),
      LegalSection(
        heading: '7. Festival Recommendations',
        paragraphs: [
          'Festival recommendations are suggestions generated from sample festival information and, where implemented, selected user preferences.',
          'Recommendations do not guarantee that an event will match your interests, meet your accessibility needs, or satisfy particular environmental expectations. You remain responsible for checking the relevant event information before making real-world decisions.',
        ],
      ),
      LegalSection(
        heading: '8. Tickets, Payments, and Organizer Functions',
        paragraphs: [
          'Festival Buddy does not sell valid tickets, process payments, confirm reservations, or enter into agreements on behalf of festival organisers. Any ticket, checkout, QR-code, organiser-publishing, or administrator screen is included for demonstration purposes only. Completing a simulated action does not:',
        ],
        bullets: [
          'Purchase a ticket or grant access to an event.',
          'Reserve a place or create a booking.',
          'Publish a live festival listing.',
          'Verify an organiser\'s identity or environmental claims.',
          'Establish a partnership with a festival organiser.',
        ],
      ),
      LegalSection(
        heading: '9. Submitted Content and Feedback',
        paragraphs: [
          'Do not enter real payment information into the prototype. Where the prototype allows reports, sample listings, or other submissions, provide only material you have permission to share. Use fictional information where possible and do not include unnecessary personal information.',
          'You retain any rights you hold in your own submitted material. By submitting material for testing, you allow the project team to use and display it only as reasonably necessary to operate, test, assess, and improve the prototype, subject to the Privacy Notice and applicable rights. The team may remove submitted material that is unlawful, inappropriate, misleading, or outside the agreed testing scope.',
          'Feedback is voluntary. The project team may use suggestions to improve the prototype. Identifiable feedback and screenshots will be handled in accordance with the Privacy Notice and the agreed testing arrangements.',
        ],
      ),
      LegalSection(
        heading: '10. Privacy',
        paragraphs: [
          'The separate Privacy Notice explains what personal information the prototype processes, why it is used, where it is stored, how long it is retained, and how to contact the responsible party. Please read that notice before entering information into the prototype.',
        ],
      ),
      LegalSection(
        heading: '11. Intellectual Property',
        paragraphs: [
          'Using Festival Buddy does not transfer ownership of the prototype, its code, designs, branding, documentation, or third-party materials to you. Rights in these materials remain with their respective owners and are subject to any applicable licences or educational agreements.',
          'You may use the prototype for the demonstration and testing activities agreed with the project team. Do not present the project or its materials as your own or imply that the team endorses an unrelated product or service.',
        ],
      ),
      LegalSection(
        heading: '12. Availability and Limitations',
        paragraphs: [
          'Festival Buddy is provided on an "as available" basis for educational testing. The prototype may contain errors, experience interruptions, or loss of demonstration data. The team does not promise uninterrupted availability, complete accuracy, or production-level security. Do not use the prototype as your only source of important information or as the only place to store information you need.',
        ],
      ),
      LegalSection(
        heading: '13. Suspension and End of Testing',
        paragraphs: ['The project team may restrict or end access where reasonably necessary to:'],
        bullets: [
          'Address misuse or suspected security issues.',
          'Protect participants or project information.',
          'Perform maintenance or reset the demonstration.',
          'Complete or close the educational project.',
        ],
      ),
      LegalSection(
        heading: '14. Changes to the Prototype and These Terms',
        paragraphs: [
          'You may stop using the prototype at any time. Stopping use does not automatically delete stored information; deletion requests and retention arrangements are explained in the Privacy Notice.',
          'The prototype may change during development. We will update these Terms when necessary and show the latest revision date. Significant changes affecting testing conditions or user responsibilities will be brought to participants\' attention before further testing. Where acceptance is required, participants will be asked to accept the revised Terms before continuing. Changes to personal information handling will also be reflected in the Privacy Notice.',
        ],
      ),
      LegalSection(
        heading: '15. Applicable Law and Disputes',
        paragraphs: [
          'These Terms are intended to be governed by Dutch law, without removing any mandatory protections that apply to a user. If a concern or disagreement arises, please contact the project team first so that we can try to resolve it. Nothing in these Terms prevents you from exercising applicable legal rights or bringing a matter before a competent court.',
        ],
      ),
      LegalSection(
        heading: '16. Contact',
        paragraphs: [
          'For questions about the prototype, incorrect festival information, security concerns, or these Terms, contact:',
          'Festival Buddy Project Team — Email: support@festivalbuddy.live',
        ],
      ),
    ],
  );

  static const LegalDocument organizerTerms = LegalDocument(
    type: LegalDocType.organizerTerms,
    title: 'Festival Buddy — Terms and Conditions for Organizers',
    version: organizerTermsVersion,
    lastUpdated: '6 December 2026',
    sections: [
      LegalSection(
        heading: '1. Introduction',
        paragraphs: [
          'Festival Buddy is an educational project created by a student team at Fontys. The organiser part of the prototype shows how a festival organiser could publish and manage festival information on the platform. It is made for demonstrations, user testing, and learning. It is not a live commercial platform, a ticket seller, or a festival organiser. It does not create a business relationship between you and the project team, Fontys, or any festival organiser.',
        ],
      ),
      LegalSection(
        heading: '2. Organiser Functions',
        paragraphs: ['The organiser part of the prototype may include features such as:'],
        bullets: [
          'Registering a sample organiser account.',
          'Submitting a festival listing with details such as the festival name, dates, location, description, and banner image.',
          'Adding information about facilities, transport options, and sustainability commitments.',
          'Having a listing reviewed, approved, edited, or rejected by an administrator.',
          'Viewing demonstration tickets and using a demonstration QR-code check-in screen.',
        ],
      ),
      LegalSection(
        heading: '3. Organiser Accounts and Account Security',
        paragraphs: [
          'Some features are simulated, incomplete, or unavailable. The prototype is provided without a usage fee and does not accept payments, sell tickets, or complete real bookings.',
          'Organiser accounts are demonstration accounts. A new organiser registration is placed in a pending state and must be approved by an administrator before organiser functions become available. Approval is part of the demonstration and does not verify your identity, your organisation, or the information you provide. During the demonstration, you must:',
        ],
        bullets: [
          'Use a test or fictional organisation name and a test email address wherever possible.',
          'Avoid entering passwords that you use for real accounts.',
          'Avoid entering real identity documents, government ID numbers, bank details, payment details, or other sensitive personal information. Where a form asks for a company or identification number, use a fictional value unless the project team has agreed otherwise for your test.',
          'Keep your login details private and do not share your account with others.',
          'Report suspected unauthorised access or security problems to the project team.',
          'Do not impersonate another person or organisation.',
        ],
      ),
      LegalSection(
        heading: '4. Listing Information and Accuracy',
        paragraphs: [
          'A successful login or approval demonstrates the prototype\'s behaviour only. You are responsible for the content you submit. When you submit a festival listing, you confirm that:',
        ],
        bullets: [
          'You have the right and permission to share the information, text, images, and logos you provide.',
          'The information is accurate and not misleading. If you submit fictional or sample information for testing, you should say so or use clearly fictional names.',
          'Dates, locations, prices, capacity, and transport information are not presented as official unless they genuinely are.',
          'The listing does not contain unlawful, discriminatory, abusive, or inappropriate content.',
        ],
      ),
      LegalSection(
        heading: '5. Sustainability Claims and Eco-Scores',
        paragraphs: [
          'Listings are not published as real festivals. The project team and administrators may edit, reject, or remove any listing at any time, including to correct errors or remove misleading content.',
          'Festival Buddy encourages organisers to take responsibility for the environment and visitors, for example through providing free drinking water, first aid and quiet areas, reusable cups, recycling facilities, renewable energy, bicycle parking, and public transport options.',
          'If you tick or describe a sustainability commitment in a listing, you confirm that it is true and that your festival intends to deliver it. You must not make false, exaggerated, or unsupported environmental claims. The project team may ask you to explain or provide evidence for a claim and may change or remove it if it cannot be supported.',
          'The Eco-Score shown in the prototype is an illustrative comparison based on the information organisers provide. It is not an independent environmental certification, a complete environmental impact assessment, or a guarantee of a festival\'s sustainability. Visitors can report information they believe is incorrect or misleading, and reported listings may be reviewed and corrected.',
        ],
      ),
      LegalSection(
        heading: '6. Tickets, Payments, and Check-In',
        paragraphs: [
          'Festival Buddy does not sell valid tickets, process payments, confirm reservations, or enter into agreements on behalf of festival organisers. Any ticket, checkout, QR-code, or gate-scanner screen is included for demonstration purposes only. Completing a simulated action does not:',
        ],
        bullets: [
          'Create a valid ticket or grant access to an event.',
          'Reserve a place or create a booking.',
          'Publish a live festival listing.',
          'Verify your identity, your organisation, or your environmental claims.',
          'Establish a partnership or contract between you and Festival Buddy or Fontys.',
        ],
      ),
      LegalSection(
        heading: '7. Organiser Responsibilities',
        paragraphs: [
          'Do not enter real payment information and do not present demonstration tickets, accounts, or listings as genuine. In a real deployment, organisers would remain fully responsible for their own events. In this prototype, you agree that you will:',
        ],
        bullets: [
          'Not rely on Festival Buddy to meet legal, safety, licensing, insurance, accessibility, or environmental obligations for any real event.',
          'Not use the prototype to advertise, sell, or promote a real event as if it were officially listed.',
          'Check and keep your own copies of any information you need, because demonstration data may be reset or lost.',
          'Follow the instructions of the project team during testing.',
        ],
      ),
      LegalSection(
        heading: '8. Acceptable Use',
        paragraphs: [
          'You must use the organiser functions respectfully and only for demonstration and testing purposes. You must not:',
        ],
        bullets: [
          'Use the prototype for unlawful, fraudulent, threatening, discriminatory, or abusive activities.',
          'Attempt to access information or functions without permission, including administrator functions or other organisers\' data.',
          'Request, collect, or disclose another person\'s password or personal information without authorisation.',
          'Upload malicious code or files, or damage, overload, or disrupt the prototype.',
          'Submit misleading festival information or false environmental claims.',
          'Upload material that infringes another person\'s privacy, copyright, or other rights.',
        ],
      ),
      LegalSection(
        heading: '9. Submitted Content and Feedback',
        paragraphs: [
          'You keep any rights you hold in the content you submit, such as text, images, and logos. By submitting material for testing, you allow the project team to use and display it only as reasonably necessary to operate, test, assess, and improve the prototype, subject to the Privacy Notice and applicable rights.',
          'The team may remove submitted material that is unlawful, inappropriate, misleading, or outside the agreed testing scope.',
        ],
      ),
      LegalSection(
        heading: '10. Privacy',
        paragraphs: [
          'The separate Privacy Notice explains what personal and organizational information the prototype processes, why it is used, where it is stored, how long it is retained, and how to contact the responsible party. Organiser registration may involve business contact details, so please read that notice before entering information. Enter only the information that is needed for the demonstration.',
        ],
      ),
      LegalSection(
        heading: '11. Intellectual Property',
        paragraphs: [
          'Using Festival Buddy does not transfer ownership of the prototype, its code, designs, branding, documentation, or third-party materials to you. Rights in these materials remain with their respective owners and are subject to any applicable licences or educational agreements.',
          'You keep ownership of your own logos, names, and content. Do not present the project or its materials as your own, and do not imply that the project team endorses your organisation, event, or any unrelated product or service.',
        ],
      ),
      LegalSection(
        heading: '12. Availability and Limitations',
        paragraphs: [
          'Festival Buddy is provided on an "as available" basis for educational testing. The prototype may contain errors, experience interruptions, or loss of demonstration data. The team does not promise uninterrupted availability, complete accuracy, or production-level security. Do not use the prototype as your only source of important information or as the only place to store information you need.',
        ],
      ),
      LegalSection(
        heading: '13. Approval, Suspension, and End of Testing',
        paragraphs: ['The project team may approve, reject, edit, suspend, or remove an organiser account or listing, or end access, where reasonably necessary to:'],
        bullets: [
          'Address misuse, misleading content, or suspected security issues.',
          'Protect participants or project information.',
          'Perform maintenance or reset the demonstration.',
          'Complete or close the educational project.',
        ],
      ),
      LegalSection(
        heading: '14. Changes to the Prototype and These Terms',
        paragraphs: [
          'You may stop using the prototype at any time. Stopping use does not automatically delete stored information; deletion requests and retention arrangements are explained in the Privacy Notice.',
          'The prototype may change during development. We will update these Terms when necessary and show the latest revision date. Significant changes affecting testing conditions or organiser responsibilities will be brought to participants\' attention before further testing. Where acceptance is required, participants will be asked to accept the revised Terms before continuing. Changes to personal information handling will also be reflected in the Privacy Notice.',
        ],
      ),
      LegalSection(
        heading: '15. Applicable Law and Disputes',
        paragraphs: [
          'These Terms are intended to be governed by Dutch law, without removing any mandatory protections that apply to a user. If a concern or disagreement arises, please contact the project team first so that we can try to resolve it. Nothing in these Terms prevents you from exercising applicable legal rights or bringing a matter before a competent court.',
        ],
      ),
      LegalSection(
        heading: '16. Contact',
        paragraphs: [
          'For questions about the prototype, incorrect festival information, organiser accounts, security concerns, or these Terms, contact:',
          'Festival Buddy Project Team — Email: support@festivalbuddy.live',
        ],
      ),
    ],
  );
}
