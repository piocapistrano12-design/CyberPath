import Foundation

struct RoadmapTask: Identifiable, Hashable {
    let id: String
    let title: String
    var url: String? = nil
}

struct Phase: Identifiable {
    let id: String
    let title: String
    let dates: String
    let tasks: [RoadmapTask]
}

struct LinkItem: Identifiable, Hashable {
    var id: String { url }
    let name: String
    let url: String
}

struct LinkGroup: Identifiable {
    var id: String { title }
    let title: String
    let links: [LinkItem]
}

struct QuizQuestion: Identifiable {
    var id: String { question }
    let question: String
    let options: [String]
    let answer: Int // index into options
    let why: String
}

enum URLs {
    static let google = "https://www.coursera.org/professional-certificates/google-cybersecurity"
    static let thmPricing = "https://tryhackme.com/pricing"
    static let thm = "https://tryhackme.com/"
    static let isc2 = "https://www.isc2.org/Landing/1MCC"
    static let ciscoIntro = "https://www.netacad.com/courses/introduction-to-cybersecurity"
    static let ciscoJunior = "https://www.credly.com/org/cisco/badge/junior-cybersecurity-analyst-career-path"
    static let ibm = "https://skillsbuild.org/"
    static let fortinet = "https://training.fortinet.com/"
    static let centri = "https://www.centri.org/courses/blue-team-junior-analyst-pathway-bundle"
    static let attackiq = "https://www.academy.attackiq.com/"
    static let opswat = "https://www.opswatacademy.com/courses/introduction-to-cip"
    static let qualys = "https://academy.qualys.com/learn"
    static let grc = "https://grcmastery.teachable.com/courses/2151860"
    static let secplus = "https://www.comptia.org/en/certifications/security/v8/"
    static let secplusCost = "https://app.stationx.net/articles/comptia-security-plus-exam-cost"
    static let messer = "https://www.professormesser.com/sy0-801-certification-course/sy0-801-security-plus-course/"
    static let unixguy = "https://www.youtube.com/channel/UCthRsjtSd2ZTrfgjgnBXMPw/videos"
    static let roadmapDoc = "https://claude.ai/artifact/6Aqrzg4aHK4Nm85Rg2XRVx"
}

enum Roadmap {
    static let phases: [Phase] = [
        Phase(id: "setup", title: "Set up", dates: "Before 31 Dec 2026", tasks: [
            RoadmapTask(id: "setup.aid", title: "Apply for Coursera financial aid (Google Cybersecurity Certificate)", url: URLs.google),
            RoadmapTask(id: "setup.thm", title: "Make a free TryHackMe account (30% off Premium annual until 31 Dec 2026)", url: URLs.thmPricing),
            RoadmapTask(id: "setup.isc2", title: "Only if you hold an ISC2 CC exam code: sit the exam by 31 Dec 2026", url: URLs.isc2),
            RoadmapTask(id: "setup.linkedin", title: "Set up LinkedIn: headline \"Aspiring SOC and GRC analyst\""),
        ]),
        // Ordered easiest to hardest: free intro badges, Google beginner certificate,
        // non-technical GRC, hands-on SOC labs, then the Security+ exam.
        Phase(id: "p1", title: "Phase 1: Foundations (free)", dates: "Jan 2027", tasks: [
            RoadmapTask(id: "p1.cisco", title: "Cisco Introduction to Cybersecurity (free badge)", url: URLs.ciscoIntro),
            RoadmapTask(id: "p1.ibm", title: "IBM SkillsBuild Cybersecurity Fundamentals (free badge, 80% to pass)", url: URLs.ibm),
            RoadmapTask(id: "p1.badges", title: "Add both badges to LinkedIn"),
            RoadmapTask(id: "p1.thm", title: "TryHackMe free rooms: Linux and networking basics", url: URLs.thm),
            RoadmapTask(id: "p1.vm", title: "Install a Linux VM (VirtualBox + Ubuntu) and use the terminal daily"),
        ]),
        Phase(id: "p2", title: "Phase 2: Google Cybersecurity Certificate", dates: "Feb–Apr 2027", tasks: [
            RoadmapTask(id: "p2.fortinet", title: "Fortinet NSE 1 and NSE 2 (free)", url: URLs.fortinet),
            RoadmapTask(id: "p2.google", title: "Finish all 9 courses (about 170 hours)", url: URLs.google),
            RoadmapTask(id: "p2.github", title: "Save every lab to a public GitHub repo with a write-up"),
            RoadmapTask(id: "p2.discount", title: "Claim the Security+ exam discount for Google graduates"),
        ]),
        Phase(id: "p4", title: "Phase 3: GRC Mastery", dates: "May–Jun 2027", tasks: [
            RoadmapTask(id: "p4.preview", title: "Watch the 3 free preview lessons", url: URLs.grc),
            RoadmapTask(id: "p4.buy", title: "Buy GRC Mastery ($499) or do a free NIST CSF risk assessment project", url: URLs.grc),
            RoadmapTask(id: "p4.modules", title: "Finish all 11 modules and both ISO 27001 sections"),
            RoadmapTask(id: "p4.capstone", title: "Do the NIST capstone and add it to your portfolio"),
            RoadmapTask(id: "p4.jobmodule", title: "Do the job-search bonus module"),
            RoadmapTask(id: "p4.badge", title: "Add the certificate and Credly badge to LinkedIn"),
            RoadmapTask(id: "p3.resume", title: "Rewrite your resume: list labs as experience"),
            RoadmapTask(id: "p3.apply", title: "Month 6: start applying for jobs"),
        ]),
        Phase(id: "p3", title: "Phase 4: TryHackMe SOC Level 1", dates: "Jul–Aug 2027", tasks: [
            RoadmapTask(id: "p3.premium", title: "Buy TryHackMe Premium (annual plan, ideally on sale)", url: URLs.thmPricing),
            RoadmapTask(id: "p3.cisco", title: "Cisco Junior Cybersecurity Analyst Career Path (free badge, 70%)", url: URLs.ciscoJunior),
            RoadmapTask(id: "p3.soc1", title: "Finish the SOC Level 1 path and download the certificate", url: URLs.thm),
            RoadmapTask(id: "p3.writeups", title: "Write up 3 investigations as incident reports on GitHub"),
        ]),
        Phase(id: "p5", title: "Phase 5: CompTIA Security+ (SY0-801)", dates: "Sep–Oct 2027", tasks: [
            RoadmapTask(id: "p5.messer", title: "Professor Messer free SY0-801 videos (check the course is complete)", url: URLs.messer),
            RoadmapTask(id: "p5.practice", title: "Practice tests until well above the 750 pass mark"),
            RoadmapTask(id: "p5.voucher", title: "Buy the voucher: Google discount or StationX ($373.15)", url: URLs.secplusCost),
            RoadmapTask(id: "p5.exam", title: "Book and pass the exam", url: URLs.secplus),
        ]),
        Phase(id: "job", title: "Job hunt", dates: "From Jun 2027", tasks: [
            RoadmapTask(id: "job.roles", title: "Target SOC tier 1, junior GRC, junior IAM, vuln scan reporting, junior consultant"),
            RoadmapTask(id: "job.resume", title: "One-page resume with GitHub and Credly links"),
            RoadmapTask(id: "job.apply", title: "Apply to 5 to 10 jobs every week"),
            RoadmapTask(id: "job.linkedin", title: "Post one thing you learned on LinkedIn every week"),
            RoadmapTask(id: "job.interview", title: "Review LetsDefend SOC Fundamentals topics before SOC interviews"),
        ]),
    ]
}

enum Links {
    static let groups: [LinkGroup] = [
        LinkGroup(title: "Main programs", links: [
            LinkItem(name: "Google Cybersecurity Certificate (Coursera)", url: URLs.google),
            LinkItem(name: "TryHackMe pricing and plans", url: URLs.thmPricing),
            LinkItem(name: "GRC Mastery (UnixGuy)", url: URLs.grc),
            LinkItem(name: "CompTIA Security+ V8 (SY0-801)", url: URLs.secplus),
            LinkItem(name: "Security+ exam cost and vouchers (StationX)", url: URLs.secplusCost),
            LinkItem(name: "Professor Messer free Security+ videos", url: URLs.messer),
        ]),
        LinkGroup(title: "Free courses with a certificate or badge", links: [
            LinkItem(name: "Cisco Introduction to Cybersecurity", url: URLs.ciscoIntro),
            LinkItem(name: "Cisco Junior Cybersecurity Analyst Career Path", url: URLs.ciscoJunior),
            LinkItem(name: "IBM SkillsBuild Cybersecurity Fundamentals", url: URLs.ibm),
            LinkItem(name: "Fortinet NSE 1 and NSE 2", url: URLs.fortinet),
            LinkItem(name: "Centri Blue Team Junior Analyst Pathway", url: URLs.centri),
            LinkItem(name: "AttackIQ Academy Foundations", url: URLs.attackiq),
            LinkItem(name: "OPSWAT Introduction to Critical Infrastructure Protection", url: URLs.opswat),
            LinkItem(name: "Qualys training", url: URLs.qualys),
        ]),
        LinkGroup(title: "UnixGuy and your roadmap", links: [
            LinkItem(name: "UnixGuy YouTube channel", url: URLs.unixguy),
            LinkItem(name: "Your roadmap doc", url: URLs.roadmapDoc),
            LinkItem(name: "ISC2 free CC program ending", url: URLs.isc2),
        ]),
    ]
}

enum Quiz {
    static let questions: [QuizQuestion] = [
        QuizQuestion(question: "An attacker changes a bank transfer amount while it travels over the network. Which part of the CIA triad is broken?",
                     options: ["Confidentiality", "Integrity", "Availability", "Non-repudiation"], answer: 1,
                     why: "Integrity means data is not changed without permission."),
        QuizQuestion(question: "Which port does HTTPS use by default?",
                     options: ["80", "22", "443", "3389"], answer: 2,
                     why: "HTTPS uses TCP 443. Port 80 is plain HTTP."),
        QuizQuestion(question: "Which port does SSH use by default?",
                     options: ["21", "22", "23", "25"], answer: 1,
                     why: "SSH uses TCP 22. Telnet (23) sends everything in clear text."),
        QuizQuestion(question: "DNS mainly uses which port?",
                     options: ["53", "67", "110", "161"], answer: 0,
                     why: "DNS uses port 53, mostly over UDP."),
        QuizQuestion(question: "An email pretends to be from your bank and asks you to log in through a link. What is this?",
                     options: ["Phishing", "DDoS", "SQL injection", "Brute force"], answer: 0,
                     why: "Phishing tricks people into giving credentials through fake messages."),
        QuizQuestion(question: "Which Linux command changes file permissions?",
                     options: ["chown", "chmod", "ls -l", "grep"], answer: 1,
                     why: "chmod changes permissions; chown changes the owner; ls -l only shows them."),
        QuizQuestion(question: "What does a SIEM do?",
                     options: ["Blocks all malware", "Collects and correlates logs to detect security events", "Encrypts hard drives", "Scans code for bugs"], answer: 1,
                     why: "A SIEM gathers logs from many systems and raises alerts for analysts."),
        QuizQuestion(question: "Which is real multi-factor authentication?",
                     options: ["Password and security question", "Two different passwords", "Password and a code from an authenticator app", "Username and password"], answer: 2,
                     why: "MFA needs different factor types: something you know plus something you have."),
        QuizQuestion(question: "What does \"least privilege\" mean?",
                     options: ["Give users only the access they need for their job", "Give admins all access", "Remove all passwords", "Let users pick their own access"], answer: 0,
                     why: "Least privilege limits the damage if an account is misused."),
        QuizQuestion(question: "A lock on the server room door is which type of control?",
                     options: ["Technical", "Managerial", "Physical", "Corrective"], answer: 2,
                     why: "Locks, fences and guards are physical controls."),
        QuizQuestion(question: "Which of these is symmetric encryption?",
                     options: ["RSA", "AES", "ECC", "Diffie-Hellman"], answer: 1,
                     why: "AES uses the same key to encrypt and decrypt. RSA and ECC are asymmetric."),
        QuizQuestion(question: "What does a hash such as SHA-256 give you?",
                     options: ["A one-way fingerprint to check integrity", "A way to decrypt files", "A firewall rule", "A stronger password policy"], answer: 0,
                     why: "Hashes are one-way: the same input always gives the same fingerprint."),
        QuizQuestion(question: "In risk management, risk is usually measured as:",
                     options: ["Cost × time", "Likelihood × impact", "Threats − controls", "Assets + users"], answer: 1,
                     why: "Risk combines how likely an event is with how bad it would be."),
        QuizQuestion(question: "Which framework has the functions Govern, Identify, Protect, Detect, Respond, Recover?",
                     options: ["ISO 27001", "PCI DSS", "NIST CSF 2.0", "MITRE ATT&CK"], answer: 2,
                     why: "NIST Cybersecurity Framework 2.0 added Govern to the original five functions."),
        QuizQuestion(question: "ISO 27001 is a standard for:",
                     options: ["Card payments", "An information security management system (ISMS)", "Network cabling", "Software testing"], answer: 1,
                     why: "ISO 27001 sets the requirements for an ISMS, which auditors check."),
        QuizQuestion(question: "What is the main job of a tier 1 SOC analyst?",
                     options: ["Write company policy", "Monitor and triage alerts, escalate real incidents", "Build the network", "Sell security products"], answer: 1,
                     why: "Tier 1 watches alerts, filters false positives and escalates real ones."),
        QuizQuestion(question: "In the classic NIST SP 800-61 Rev. 2 incident response lifecycle, what comes first?",
                     options: ["Containment", "Detection and analysis", "Preparation", "Lessons learned"], answer: 2,
                     why: "Preparation comes first: plans, tools and training before an incident."),
        QuizQuestion(question: "Which tool captures and inspects network packets?",
                     options: ["Wireshark", "Excel", "chmod", "BitLocker"], answer: 0,
                     why: "Wireshark captures traffic so you can read each packet."),
        QuizQuestion(question: "Which Windows Security event ID means a failed logon?",
                     options: ["4624", "4625", "4720", "1102"], answer: 1,
                     why: "4625 is a failed logon; 4624 is a successful one."),
        QuizQuestion(question: "Third-party risk management (TPRM) is about:",
                     options: ["Risks from vendors and suppliers", "Hiring a third SOC analyst", "Backing up data three times", "Firewall rule order"], answer: 0,
                     why: "TPRM checks the security of companies you share data or systems with."),
        QuizQuestion(question: "Which port does RDP (Windows Remote Desktop) use by default?",
                     options: ["445", "22", "3389", "8080"], answer: 2,
                     why: "RDP uses TCP 3389. Attackers scan for it, so it should not be open to the internet."),
        QuizQuestion(question: "Which attack puts malicious input into a website's database query?",
                     options: ["SQL injection", "Phishing", "ARP spoofing", "Tailgating"], answer: 0,
                     why: "SQL injection works when user input is placed in a query without parameters or checks."),
        QuizQuestion(question: "What does TLS protect?",
                     options: ["Data on a stolen laptop", "A server room", "Backups on tape", "Data while it travels over the network"], answer: 3,
                     why: "TLS encrypts data in transit. Disk encryption protects data at rest."),
        QuizQuestion(question: "Which Linux command shows the end of a log file and keeps following it?",
                     options: ["head -n", "tail -f", "cat -A", "ls -a"], answer: 1,
                     why: "tail -f prints new lines as they are written, which is handy when watching logs."),
        QuizQuestion(question: "Many accounts each get one or two tries with the same common password. What is this?",
                     options: ["Brute force on one account", "Password spraying", "Credential stuffing", "Keylogging"], answer: 1,
                     why: "Spraying tries few passwords on many accounts to avoid lockouts."),
        QuizQuestion(question: "What is credential stuffing?",
                     options: ["Guessing every possible password", "Sending fake login emails", "Stealing session cookies", "Trying leaked username and password pairs on other sites"], answer: 3,
                     why: "It works because people reuse passwords. Unique passwords and MFA stop it."),
        QuizQuestion(question: "Which Windows Security event ID means a successful logon?",
                     options: ["4624", "4625", "4720", "1102"], answer: 0,
                     why: "4624 is a successful logon. 4720 is a new user account and 1102 is a cleared audit log."),
        QuizQuestion(question: "Windows Security event 1102 means:",
                     options: ["A user logged off", "A service was installed", "The audit log was cleared", "A password was changed"], answer: 2,
                     why: "Clearing the audit log can be an attacker hiding their tracks, so it deserves a look."),
        QuizQuestion(question: "What is a false positive in a SOC?",
                     options: ["An attack that raised no alert", "A confirmed incident", "A broken sensor", "An alert for activity that is not malicious"], answer: 3,
                     why: "A missed attack is a false negative, which is usually worse."),
        QuizQuestion(question: "What does MITRE ATT&CK describe?",
                     options: ["Laws about data privacy", "Card payment rules", "Tactics and techniques attackers use", "How to configure a router"], answer: 2,
                     why: "Analysts map alerts to ATT&CK techniques to see what an attacker is trying to do."),
        QuizQuestion(question: "What does an EDR tool watch?",
                     options: ["Activity on endpoints such as laptops and servers", "Only email", "Only the office doors", "Only DNS records"], answer: 0,
                     why: "EDR means endpoint detection and response. It can also isolate a device."),
        QuizQuestion(question: "What is the difference between an IDS and an IPS?",
                     options: ["An IDS blocks, an IPS only alerts", "An IDS alerts, an IPS can also block", "They are the same", "An IPS only checks email"], answer: 1,
                     why: "Detection versus prevention: an IPS sits in the traffic path and can stop it."),
        QuizQuestion(question: "Encrypting files and asking for money to unlock them is:",
                     options: ["Spyware", "A rootkit", "Ransomware", "Adware"], answer: 2,
                     why: "Offline, tested backups are one of the best defences against ransomware."),
        QuizQuestion(question: "Which control makes sure one person can't both request and approve a payment?",
                     options: ["Single sign-on", "Encryption", "Job rotation", "Separation of duties"], answer: 3,
                     why: "Splitting the steps means fraud needs two people working together."),
        QuizQuestion(question: "A company buys cyber insurance. Which risk response is this?",
                     options: ["Avoid", "Transfer", "Accept", "Ignore"], answer: 1,
                     why: "The four usual responses are avoid, transfer, mitigate and accept."),
        QuizQuestion(question: "The risk that remains after controls are applied is called:",
                     options: ["Residual risk", "Inherent risk", "Zero risk", "Threat"], answer: 0,
                     why: "Inherent risk is the level before controls. Residual risk is what is left."),
        QuizQuestion(question: "Which of these is a private IPv4 address?",
                     options: ["8.8.8.8", "1.1.1.1", "203.0.113.5", "192.168.1.10"], answer: 3,
                     why: "Private ranges are 10.0.0.0/8, 172.16.0.0/12 and 192.168.0.0/16."),
        QuizQuestion(question: "Which protocol gives a device its IP address automatically?",
                     options: ["DNS", "DHCP", "FTP", "SMTP"], answer: 1,
                     why: "DHCP hands out addresses. DNS turns names into addresses."),
        QuizQuestion(question: "What does a SOC 2 report cover?",
                     options: ["The number of SOC analysts", "Network speed", "A service company's controls for security and related criteria", "Software licences"], answer: 2,
                     why: "SOC 2 uses the Trust Services Criteria: security, availability, processing integrity, confidentiality and privacy."),
        QuizQuestion(question: "You think a laptop has active malware. What is the best first containment step?",
                     options: ["Isolate it from the network", "Delete all its files", "Ignore it until Monday", "Post about it online"], answer: 0,
                     why: "Isolation stops the spread and keeps evidence for the investigation."),
    ]
}
