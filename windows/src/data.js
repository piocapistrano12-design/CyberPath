// Roadmap, links, quiz and reminder dates. Same content as the Mac app (Sources/Data.swift, Sources/App.swift).
const URLS = {
  google: "https://www.coursera.org/professional-certificates/google-cybersecurity",
  thmPricing: "https://tryhackme.com/pricing",
  thm: "https://tryhackme.com/",
  isc2: "https://www.isc2.org/insights/2026/04/one-million-certified-cyber-conclusion",
  ciscoIntro: "https://www.netacad.com/courses/introduction-to-cybersecurity",
  ciscoJunior: "https://www.credly.com/org/cisco/badge/junior-cybersecurity-analyst-career-path",
  ibm: "https://skillsbuild.org/",
  fortinet: "https://training.fortinet.com/",
  centri: "https://www.centri.org/courses/blue-team-junior-analyst-pathway-bundle",
  attackiq: "https://www.academy.attackiq.com/",
  opswat: "https://www.opswatacademy.com/courses/introduction-to-cip",
  qualys: "https://www.qualys.com/training/",
  grc: "https://grcmastery.teachable.com/courses/2151860",
  secplus: "https://www.comptia.org/en/certifications/security/v8/",
  secplusCost: "https://app.stationx.net/articles/comptia-security-plus-exam-cost",
  messer: "https://www.professormesser.com/security-plus/sy0-701/sy0-701-video/sy0-701-comptia-security-plus-course/",
  unixguy: "https://www.youtube.com/channel/UCthRsjtSd2ZTrfgjgnBXMPw/videos",
};

const t = (id, title, url) => ({ id, title, url });

// Ordered easiest to hardest: free intro badges, Google beginner certificate,
// non-technical GRC, hands-on SOC labs, then the Security+ exam.
const PHASES = [
  { id: "setup", title: "Set up", dates: "Before 31 Dec 2026", tasks: [
    t("setup.aid", "Apply for Coursera financial aid (Google Cybersecurity Certificate)", URLS.google),
    t("setup.thm", "Make a free TryHackMe account (30% off Premium annual until 31 Dec)", URLS.thmPricing),
    t("setup.isc2", "Only if you hold an ISC2 CC exam code: sit the exam by 31 Dec 2026", URLS.isc2),
    t("setup.linkedin", "Set up LinkedIn: headline \"Aspiring SOC and GRC analyst\""),
  ]},
  { id: "p1", title: "Phase 1: Foundations (free)", dates: "Jan 2027", tasks: [
    t("p1.cisco", "Cisco Introduction to Cybersecurity (free badge)", URLS.ciscoIntro),
    t("p1.ibm", "IBM SkillsBuild Cybersecurity Fundamentals (free badge, 80% to pass)", URLS.ibm),
    t("p1.badges", "Add both badges to LinkedIn"),
    t("p1.thm", "TryHackMe free rooms: Linux and networking basics", URLS.thm),
    t("p1.vm", "Install a Linux VM (VirtualBox + Ubuntu) and use the terminal daily"),
  ]},
  { id: "p2", title: "Phase 2: Google Cybersecurity Certificate", dates: "Feb–Apr 2027", tasks: [
    t("p2.fortinet", "Fortinet NSE 1 and NSE 2 (free)", URLS.fortinet),
    t("p2.google", "Finish all 9 courses (about 170 hours)", URLS.google),
    t("p2.github", "Save every lab to a public GitHub repo with a write-up"),
    t("p2.discount", "Claim the Security+ exam discount for Google graduates"),
  ]},
  { id: "p4", title: "Phase 3: GRC Mastery", dates: "May–Jun 2027", tasks: [
    t("p4.preview", "Watch the 3 free preview lessons", URLS.grc),
    t("p4.buy", "Buy GRC Mastery ($499) or do a free NIST CSF risk assessment project", URLS.grc),
    t("p4.modules", "Finish all 11 modules and both ISO 27001 sections"),
    t("p4.capstone", "Do the NIST capstone and add it to your portfolio"),
    t("p4.jobmodule", "Do the job-search bonus module"),
    t("p4.badge", "Add the certificate and Credly badge to LinkedIn"),
    t("p3.resume", "Rewrite your resume: list labs as experience"),
    t("p3.apply", "Month 6: start applying for jobs"),
  ]},
  { id: "p3", title: "Phase 4: TryHackMe SOC Level 1", dates: "Jul–Aug 2027", tasks: [
    t("p3.premium", "Buy TryHackMe Premium (annual plan, ideally on sale)", URLS.thmPricing),
    t("p3.cisco", "Cisco Junior Cybersecurity Analyst Career Path (free badge, 70%)", URLS.ciscoJunior),
    t("p3.soc1", "Finish the SOC Level 1 path and download the certificate", URLS.thm),
    t("p3.writeups", "Write up 3 investigations as incident reports on GitHub"),
  ]},
  { id: "p5", title: "Phase 5: CompTIA Security+ (SY0-801)", dates: "Sep–Oct 2027", tasks: [
    t("p5.messer", "Professor Messer free videos (make sure they say SY0-801)", URLS.messer),
    t("p5.practice", "Practice tests until well above the 750 pass mark"),
    t("p5.voucher", "Buy the voucher: Google discount or StationX ($373.15)", URLS.secplusCost),
    t("p5.exam", "Book and pass the exam", URLS.secplus),
  ]},
  { id: "job", title: "Job hunt", dates: "From Jun 2027", tasks: [
    t("job.roles", "Target SOC tier 1, junior GRC, junior IAM, vuln scan reporting, junior consultant"),
    t("job.resume", "One-page resume with GitHub and Credly links"),
    t("job.apply", "Apply to 5 to 10 jobs every week"),
    t("job.linkedin", "Post one thing you learned on LinkedIn every week"),
    t("job.interview", "Review LetsDefend SOC Fundamentals topics before SOC interviews"),
  ]},
];

const l = (name, url) => ({ name, url });
const LINKS = [
  { title: "Main programs", links: [
    l("Google Cybersecurity Certificate (Coursera)", URLS.google),
    l("TryHackMe pricing and plans", URLS.thmPricing),
    l("GRC Mastery (UnixGuy)", URLS.grc),
    l("CompTIA Security+ V8 (SY0-801)", URLS.secplus),
    l("Security+ exam cost and vouchers (StationX)", URLS.secplusCost),
    l("Professor Messer free Security+ videos", URLS.messer),
  ]},
  { title: "Free courses with a certificate or badge", links: [
    l("Cisco Introduction to Cybersecurity", URLS.ciscoIntro),
    l("Cisco Junior Cybersecurity Analyst Career Path", URLS.ciscoJunior),
    l("IBM SkillsBuild Cybersecurity Fundamentals", URLS.ibm),
    l("Fortinet NSE 1 and NSE 2", URLS.fortinet),
    l("Centri Blue Team Junior Analyst Pathway", URLS.centri),
    l("AttackIQ Academy Foundations", URLS.attackiq),
    l("OPSWAT Introduction to Critical Infrastructure Protection", URLS.opswat),
    l("Qualys training", URLS.qualys),
  ]},
  { title: "UnixGuy", links: [
    l("UnixGuy YouTube channel", URLS.unixguy),
    l("ISC2 free CC program ending", URLS.isc2),
  ]},
];

const q = (question, options, answer, why) => ({ question, options, answer, why });
const QUIZ = [
  q("An attacker changes a bank transfer amount while it travels over the network. Which part of the CIA triad is broken?", ["Confidentiality", "Integrity", "Availability", "Non-repudiation"], 1, "Integrity means data is not changed without permission."),
  q("Which port does HTTPS use by default?", ["80", "22", "443", "3389"], 2, "HTTPS uses TCP 443. Port 80 is plain HTTP."),
  q("Which port does SSH use by default?", ["21", "22", "23", "25"], 1, "SSH uses TCP 22. Telnet (23) sends everything in clear text."),
  q("DNS mainly uses which port?", ["53", "67", "110", "161"], 0, "DNS uses port 53, mostly over UDP."),
  q("An email pretends to be from your bank and asks you to log in through a link. What is this?", ["Phishing", "DDoS", "SQL injection", "Brute force"], 0, "Phishing tricks people into giving credentials through fake messages."),
  q("Which Linux command changes file permissions?", ["chown", "chmod", "ls -l", "grep"], 1, "chmod changes permissions; chown changes the owner; ls -l only shows them."),
  q("What does a SIEM do?", ["Blocks all malware", "Collects and correlates logs to detect security events", "Encrypts hard drives", "Scans code for bugs"], 1, "A SIEM gathers logs from many systems and raises alerts for analysts."),
  q("Which is real multi-factor authentication?", ["Password and security question", "Two different passwords", "Password and a code from an authenticator app", "Username and password"], 2, "MFA needs different factor types: something you know plus something you have."),
  q("What does \"least privilege\" mean?", ["Give users only the access they need for their job", "Give admins all access", "Remove all passwords", "Let users pick their own access"], 0, "Least privilege limits the damage if an account is misused."),
  q("A lock on the server room door is which type of control?", ["Technical", "Managerial", "Physical", "Corrective"], 2, "Locks, fences and guards are physical controls."),
  q("Which of these is symmetric encryption?", ["RSA", "AES", "ECC", "Diffie-Hellman"], 1, "AES uses the same key to encrypt and decrypt. RSA and ECC are asymmetric."),
  q("What does a hash such as SHA-256 give you?", ["A one-way fingerprint to check integrity", "A way to decrypt files", "A firewall rule", "A stronger password policy"], 0, "Hashes are one-way: the same input always gives the same fingerprint."),
  q("In risk management, risk is usually measured as:", ["Cost × time", "Likelihood × impact", "Threats − controls", "Assets + users"], 1, "Risk combines how likely an event is with how bad it would be."),
  q("Which framework has the functions Govern, Identify, Protect, Detect, Respond, Recover?", ["ISO 27001", "PCI DSS", "NIST CSF 2.0", "MITRE ATT&CK"], 2, "NIST Cybersecurity Framework 2.0 added Govern to the original five functions."),
  q("ISO 27001 is a standard for:", ["Card payments", "An information security management system (ISMS)", "Network cabling", "Software testing"], 1, "ISO 27001 sets the requirements for an ISMS, which auditors check."),
  q("What is the main job of a tier 1 SOC analyst?", ["Write company policy", "Monitor and triage alerts, escalate real incidents", "Build the network", "Sell security products"], 1, "Tier 1 watches alerts, filters false positives and escalates real ones."),
  q("In the classic NIST SP 800-61 Rev. 2 incident response lifecycle, what comes first?", ["Containment", "Detection and analysis", "Preparation", "Lessons learned"], 2, "Preparation comes first: plans, tools and training before an incident."),
  q("Which tool captures and inspects network packets?", ["Wireshark", "Excel", "chmod", "BitLocker"], 0, "Wireshark captures traffic so you can read each packet."),
  q("Which Windows Security event ID means a failed logon?", ["4624", "4625", "4720", "1102"], 1, "4625 is a failed logon; 4624 is a successful one."),
  q("Third-party risk management (TPRM) is about:", ["Risks from vendors and suppliers", "Hiring a third SOC analyst", "Backing up data three times", "Firewall rule order"], 0, "TPRM checks the security of companies you share data or systems with."),
];

const REMINDERS = [
  ["2026-12-15T09:00", "Apply for Coursera financial aid for the Google Cybersecurity Certificate."],
  ["2026-12-29T09:00", "TryHackMe 30% off Premium annual ends 31 December."],
  ["2026-12-30T09:00", "Only if you hold an ISC2 CC exam code: it expires 31 December."],
  ["2027-01-04T19:00", "Phase 1 starts: foundations, Cisco and IBM free badges."],
  ["2027-02-01T19:00", "Phase 2 starts: Google Cybersecurity Certificate."],
  ["2027-05-03T19:00", "Phase 3 starts: GRC Mastery."],
  ["2027-06-01T09:00", "Month 6: start applying for jobs, 5 to 10 a week."],
  ["2027-07-05T19:00", "Phase 4 starts: TryHackMe SOC Level 1."],
  ["2027-09-06T19:00", "Phase 5 starts: CompTIA Security+ SY0-801."],
].map(([iso, text]) => ({ id: iso, date: new Date(iso), text }));

const CyberData = { URLS, PHASES, LINKS, QUIZ, REMINDERS };
if (typeof module !== "undefined") module.exports = CyberData; else window.CyberData = CyberData;
