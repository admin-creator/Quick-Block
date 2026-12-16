#!/usr/bin/env python3
"""Single source for the app's English and Hindi strings. Run after editing: python3 tools/strings.py"""
from pathlib import Path

S = r'''
tab.home|Home|होम
tab.safari|Safari|Safari
tab.files|File check|फ़ाइल जाँच
tab.history|History|इतिहास
tab.account|Account|खाता
common.cancel|Cancel|रद्द करें
common.ok|OK|ठीक है
common.retry|Try again|फिर कोशिश करें
common.loading|Loading…|लोड हो रहा है…
home.status|Protection status|सुरक्षा स्थिति
home.statusNote|Reflects only the last supported check. It does not mean your whole iPhone has been scanned.|यह केवल पिछली समर्थित जाँच दिखाता है। इसका मतलब यह नहीं कि आपका पूरा iPhone स्कैन हुआ है।
home.notChecked|No check run yet|अभी कोई जाँच नहीं हुई
home.scope.device|Supported iOS status checks|समर्थित iOS स्थिति जाँच
home.scope.file|Selected file check|चुनी गई फ़ाइल की जाँच
home.check|Check device status|डिवाइस की स्थिति जाँचें
home.checking|Checking supported iOS settings…|समर्थित iOS सेटिंग्स जाँची जा रही हैं…
home.viewResult|View this result|यह परिणाम देखें
home.lastCheck|Last completed check|पिछली पूरी हुई जाँच
home.noCheck|Nothing has been checked yet.|अभी तक कुछ नहीं जाँचा गया।
home.safari|Safari extension|Safari एक्सटेंशन
home.alerts|Recent alerts|हाल की चेतावनियाँ
home.noAlerts|No alerts in your history.|आपके इतिहास में कोई चेतावनी नहीं है।
scan.deviceTitle|iOS status check|iOS स्थिति जाँच
outcome.noWarnings|No warnings from these limited checks|इन सीमित जाँचों से कोई चेतावनी नहीं
outcome.warnings|Warnings to review|समीक्षा के लिए चेतावनियाँ
outcome.threatConfirmed|Threat confirmed by scanning engine|स्कैनिंग इंजन ने खतरे की पुष्टि की
outcome.incomplete|Check incomplete|जाँच अधूरी
status.inProgress|In progress|जारी है
status.completed|Completed|पूरी हुई
status.cancelled|Stopped before finishing|पूरा होने से पहले रोकी गई
status.failed|Could not complete|पूरी नहीं हो सकी
severity.info|Information|जानकारी
severity.warning|Warning, not a confirmed threat|चेतावनी, पुष्ट खतरा नहीं
severity.confirmedThreat|Confirmed threat|पुष्ट खतरा
finding.eicarTestFile|This is the standard antivirus test file (EICAR). It is harmless and is not real malware.|यह मानक एंटीवायरस टेस्ट फ़ाइल (EICAR) है। यह हानिरहित है, असली मैलवेयर नहीं।
finding.executable|This looks like a program for a computer. It cannot run on iPhone, but could harm another device.|यह कंप्यूटर प्रोग्राम जैसा लगता है। यह iPhone पर नहीं चलता, पर दूसरे डिवाइस को नुकसान पहुँचा सकता है।
finding.script|This is a script. Scripts can run commands on a computer.|यह एक स्क्रिप्ट है। स्क्रिप्ट कंप्यूटर पर कमांड चला सकती है।
finding.configurationProfile|This is a configuration profile. Installing one can change how your iPhone behaves. Only install profiles from someone you trust.|यह कॉन्फ़िगरेशन प्रोफ़ाइल है। इसे इंस्टॉल करने से आपके iPhone का व्यवहार बदल सकता है। केवल भरोसेमंद स्रोत की प्रोफ़ाइल इंस्टॉल करें।
finding.officeMacros|This office document contains macros, which can run code.|इस ऑफ़िस दस्तावेज़ में मैक्रो हैं, जो कोड चला सकते हैं।
finding.pdfActiveContent|This PDF contains markers for scripts or launch actions.|इस PDF में स्क्रिप्ट या लॉन्च क्रिया के संकेत हैं।
finding.typeMismatch|The contents do not match the file name's extension.|फ़ाइल की सामग्री उसके एक्सटेंशन से मेल नहीं खाती।
finding.doubleExtension|The name has two extensions, a common disguise.|नाम में दो एक्सटेंशन हैं, जो धोखे का आम तरीका है।
finding.hiddenNameCharacters|The name contains hidden characters that can reverse how it is displayed.|नाम में छिपे अक्षर हैं जो उसे उल्टा दिखा सकते हैं।
finding.androidPackage|This is an Android app package. It cannot be installed on iPhone.|यह Android ऐप पैकेज है। इसे iPhone पर इंस्टॉल नहीं किया जा सकता।
finding.emptyFile|The file is empty, so there was nothing to check.|फ़ाइल खाली है, इसलिए जाँचने को कुछ नहीं था।
finding.engineThreat|The scanning engine identified a threat.|स्कैनिंग इंजन ने एक खतरा पहचाना।
finding.noPasscode|No passcode is set on this iPhone.|इस iPhone पर कोई पासकोड सेट नहीं है।
finding.screenCaptured|The screen is currently being recorded or mirrored.|अभी स्क्रीन रिकॉर्ड या मिरर हो रही है।
result.title|Result|परिणाम
result.findings|What was found|क्या मिला
result.facts|What iOS reported|iOS ने क्या बताया
result.fingerprint|File fingerprint (SHA-256)|फ़ाइल फ़िंगरप्रिंट (SHA-256)
result.nextSteps|Safe next steps|अगले सुरक्षित कदम
result.noEngine|Malware scanning is unavailable: no scanning engine or threat database is connected. This file was NOT checked for malware.|मैलवेयर स्कैनिंग उपलब्ध नहीं है: कोई स्कैनिंग इंजन या खतरा डेटाबेस जुड़ा नहीं है। इस फ़ाइल की मैलवेयर के लिए जाँच नहीं हुई।
result.engineUsed|A scanning engine also checked this file.|एक स्कैनिंग इंजन ने भी इस फ़ाइल को जाँचा।
result.limitsFile|Only the file's name, type and a few structural markers were checked. No warnings does not mean the file is safe.|केवल फ़ाइल का नाम, प्रकार और कुछ संरचना संकेत जाँचे गए। चेतावनी न होने का मतलब यह नहीं कि फ़ाइल सुरक्षित है।
result.limitsDevice|These are limited iOS status checks, not a malware scan of your device or apps.|ये सीमित iOS स्थिति जाँचें हैं, आपके डिवाइस या ऐप्स का मैलवेयर स्कैन नहीं।
next.update|Keep iOS up to date in Settings > General > Software Update.|सेटिंग्स > सामान्य > सॉफ़्टवेयर अपडेट में iOS अपडेट रखें।
next.passcode|Set a passcode in Settings > Face ID & Passcode.|सेटिंग्स > Face ID और पासकोड में पासकोड सेट करें।
next.dontOpen|Do not open, install or forward the file until you trust it.|भरोसा होने तक फ़ाइल को न खोलें, न इंस्टॉल करें, न आगे भेजें।
next.verifySender|Confirm with the sender through a different channel.|भेजने वाले से किसी दूसरे माध्यम से पुष्टि करें।
next.deleteIfUnsure|If you were not expecting it, consider deleting it.|यदि आपको इसकी उम्मीद नहीं थी, तो इसे हटाने पर विचार करें।
next.stillCareful|Open files only from sources you trust.|केवल भरोसेमंद स्रोतों की फ़ाइलें खोलें।
fact.iosVersion|iOS version|iOS संस्करण
fact.passcode|Passcode|पासकोड
fact.biometrics|Face ID or Touch ID|Face ID या Touch ID
fact.screenCapture|Screen being recorded or mirrored|स्क्रीन रिकॉर्ड या मिरर हो रही है
fact.lowPower|Low Power Mode|लो पावर मोड
fact.safariExtension|Shieldly Safari extension|Shieldly Safari एक्सटेंशन
value.set|Set|सेट है
value.notSet|Not set|सेट नहीं
value.unknown|Unknown|अज्ञात
value.available|Available|उपलब्ध
value.notAvailable|Not available|उपलब्ध नहीं
value.yes|Yes|हाँ
value.no|No|नहीं
value.on|On|चालू
value.off|Off|बंद
consent.title|Allow this scan?|इस स्कैन की अनुमति दें?
consent.selected|Selected file|चुनी गई फ़ाइल
consent.what|What will be checked|क्या जाँचा जाएगा
consent.why|Why|क्यों
consent.where|Where it is processed|प्रोसेसिंग कहाँ होगी
consent.server|Data sent to a server|सर्वर को भेजा गया डेटा
consent.server.none|None. Nothing from this scan leaves your iPhone.|कुछ नहीं। इस स्कैन का कोई डेटा आपके iPhone से बाहर नहीं जाता।
consent.allow|Allow scan|स्कैन की अनुमति दें
consent.file.what|The selected file's name and full contents: its fingerprint, file type and markers for risky features. This is not a malware scan.|चुनी गई फ़ाइल का नाम और पूरी सामग्री: उसका फ़िंगरप्रिंट, प्रकार और जोखिम वाले संकेत। यह मैलवेयर स्कैन नहीं है।
consent.file.why|To warn you about signs that the file may not be what it appears to be.|ताकि आपको चेताया जा सके कि फ़ाइल वैसी न हो जैसी दिखती है।
consent.file.where|On this iPhone. If the file is in a cloud folder, iOS may first download it from your provider.|इसी iPhone पर। यदि फ़ाइल क्लाउड फ़ोल्डर में है, तो iOS पहले उसे आपके प्रदाता से डाउनलोड कर सकता है।
consent.device.what|iOS version, whether a passcode and Face ID or Touch ID are available, screen recording or mirroring, Low Power Mode and the Shieldly Safari extension state. No files or other apps.|iOS संस्करण, पासकोड और Face ID या Touch ID की उपलब्धता, स्क्रीन रिकॉर्डिंग या मिररिंग, लो पावर मोड और Shieldly Safari एक्सटेंशन की स्थिति। कोई फ़ाइल या अन्य ऐप नहीं।
consent.device.why|To point out settings that affect your security.|आपकी सुरक्षा को प्रभावित करने वाली सेटिंग्स बताने के लिए।
consent.device.where|On this iPhone, using public iOS APIs.|इसी iPhone पर, सार्वजनिक iOS API से।
file.title|Selected file check|चुनी गई फ़ाइल की जाँच
file.intro|Choose one file. Nothing is read until you allow that specific check. Malware scanning is not available in this version.|एक फ़ाइल चुनें। उस जाँच की अनुमति देने तक कुछ नहीं पढ़ा जाता। इस संस्करण में मैलवेयर स्कैनिंग उपलब्ध नहीं है।
file.choose|Choose a file|फ़ाइल चुनें
file.check|Check this file|इस फ़ाइल को जाँचें
file.checkAgain|Check again|फिर जाँचें
file.checking|Checking on this iPhone…|इस iPhone पर जाँच हो रही है…
file.stop|Stop|रोकें
file.notScanned|You did not allow the scan, so the file was not read.|आपने अनुमति नहीं दी, इसलिए फ़ाइल नहीं पढ़ी गई।
file.stopped|The check was stopped.|जाँच रोक दी गई।
file.readFailed|The file could not be read. Choose it again and retry.|फ़ाइल नहीं पढ़ी जा सकी। उसे फिर चुनकर कोशिश करें।
file.delete|Delete this file…|यह फ़ाइल हटाएँ…
file.deleteTitle|Delete this file?|यह फ़ाइल हटाएँ?
file.deleteMessage|“%@” will be deleted from its current location. This may be permanent.|“%@” को उसकी जगह से हटा दिया जाएगा। यह स्थायी हो सकता है।
file.deleteConfirm|Delete file|फ़ाइल हटाएँ
file.deleted|The file was deleted.|फ़ाइल हटा दी गई।
file.deleteFailed|The file could not be deleted. Remove it in the Files app.|फ़ाइल नहीं हटाई जा सकी। Files ऐप में हटाएँ।
history.title|Alerts and history|चेतावनियाँ और इतिहास
history.filter|Show|दिखाएँ
history.all|All scans|सभी स्कैन
history.alerts|Alerts only|केवल चेतावनियाँ
history.empty|Nothing here yet.|अभी यहाँ कुछ नहीं है।
history.note|Stored only on this iPhone and not included in backups.|केवल इस iPhone पर सहेजा जाता है और बैकअप में शामिल नहीं होता।
history.clear|Clear history|इतिहास मिटाएँ
history.clearTitle|Clear all scan history?|सारा स्कैन इतिहास मिटाएँ?
history.clearMessage|This removes the local record of approvals and results. Your files are not touched.|इससे अनुमतियों और परिणामों का स्थानीय रिकॉर्ड हट जाएगा। आपकी फ़ाइलें नहीं बदलेंगी।
history.saveFailed|History could not be saved to this device.|इतिहास इस डिवाइस पर सहेजा नहीं जा सका।
record.title|Scan record|स्कैन रिकॉर्ड
record.approval|What you approved|आपने किसकी अनुमति दी
record.item|Item|आइटम
record.approvedWhat|Check|जाँच
record.approvedAt|Approved|अनुमति दी
record.finishedAt|Finished|समाप्त
record.actions|Actions you approved|आपकी स्वीकृत क्रियाएँ
record.deleteOK|File deleted|फ़ाइल हटाई गई
record.deleteFailed|Deletion failed|हटाना विफल
safari.title|Safari protection|Safari सुरक्षा
safari.status.enabled|Enabled|चालू
safari.status.disabled|Not enabled|चालू नहीं
safari.status.notReportable|iOS 26.2 or later is needed to show this. Check in Settings.|यह दिखाने के लिए iOS 26.2 या बाद का चाहिए। सेटिंग्स में देखें।
safari.status.unavailable|Could not be read|पढ़ा नहीं जा सका
safari.openSettings|Open Safari extension settings|Safari एक्सटेंशन सेटिंग्स खोलें
safari.manualHint|Open the Settings app yourself and follow the steps below.|सेटिंग्स ऐप खुद खोलें और नीचे के चरण अपनाएँ।
safari.refresh|Refresh status|स्थिति ताज़ा करें
safari.setup|How to enable|कैसे चालू करें
safari.step1|Open the Settings app.|सेटिंग्स ऐप खोलें।
safari.step2|Tap Apps, then Safari. On iOS 17, tap Safari.|ऐप्स, फिर Safari पर टैप करें। iOS 17 पर Safari पर टैप करें।
safari.step3|Tap Extensions.|एक्सटेंशन पर टैप करें।
safari.step4|Tap Shieldly.|Shieldly पर टैप करें।
safari.step5|Turn on Allow Extension.|“एक्सटेंशन की अनुमति दें” चालू करें।
safari.covers|What it does|यह क्या करता है
safari.coversText|Blocks requests from Safari to a short starter list of well-known advertising and tracking domains. Some ads and trackers will still appear.|Safari से कुछ जाने-माने विज्ञापन और ट्रैकर डोमेन की छोटी शुरुआती सूची के अनुरोध रोकता है। कुछ विज्ञापन और ट्रैकर फिर भी दिखेंगे।
safari.popups|For pop-ups, also turn on Block Pop-ups in Safari's settings.|पॉप-अप के लिए Safari सेटिंग्स में “पॉप-अप ब्लॉक करें” भी चालू करें।
safari.notCovers|What it does not do|यह क्या नहीं करता
safari.onlySafari|Applies to Safari only. It does not block ads, pop-ups or network traffic in other apps.|केवल Safari पर लागू। यह अन्य ऐप्स के विज्ञापन, पॉप-अप या नेटवर्क ट्रैफ़िक नहीं रोकता।
plans.title|Subscription plans|सदस्यता प्लान
plans.loading|Loading plans…|प्लान लोड हो रहे हैं…
plans.empty|No plans are available right now.|अभी कोई प्लान उपलब्ध नहीं है।
plans.failed|Plans could not be loaded. Check your connection.|प्लान लोड नहीं हो सके। अपना कनेक्शन जाँचें।
plans.notConfigured|Plans are unavailable: no backend is configured for this build.|प्लान उपलब्ध नहीं: इस बिल्ड में कोई बैकएंड सेट नहीं है।
plans.referencePrice|Reference price. The App Store price is not available.|संदर्भ मूल्य। App Store मूल्य उपलब्ध नहीं है।
plans.unavailable|Not available to buy right now.|अभी खरीदने के लिए उपलब्ध नहीं।
plans.active|Your current plan|आपका मौजूदा प्लान
plans.subscribe|Subscribe to %@|%@ की सदस्यता लें
plans.terms|Payment is charged to your Apple Account. Subscriptions renew automatically until cancelled at least 24 hours before the period ends. Manage or cancel in your account settings.|भुगतान आपके Apple खाते से लिया जाता है। अवधि खत्म होने से कम से कम 24 घंटे पहले रद्द न करने पर सदस्यता अपने आप नवीनीकृत होती है। खाता सेटिंग्स में प्रबंधित या रद्द करें।
purchase.success|Purchase confirmed|खरीद की पुष्टि हुई
purchase.pending|Waiting for approval. You have not been subscribed yet.|अनुमोदन की प्रतीक्षा है। अभी सदस्यता शुरू नहीं हुई।
purchase.unverified|The purchase could not be verified.|खरीद सत्यापित नहीं हो सकी।
purchase.failed|The App Store request did not complete.|App Store अनुरोध पूरा नहीं हुआ।
period.weekly|week|सप्ताह
period.monthly|month|महीना
period.quarterly|3 months|3 महीने
period.halfyearly|6 months|6 महीने
period.yearly|year|वर्ष
unit.day|%d day(s)|%d दिन
unit.week|%d week(s)|%d सप्ताह
unit.month|%d month(s)|%d महीना/महीने
unit.year|%d year(s)|%d वर्ष
account.title|Account and privacy|खाता और गोपनीयता
account.subscription|Subscription|सदस्यता
account.noSubscription|No active subscription|कोई सक्रिय सदस्यता नहीं
account.activeSubscription|Subscription active|सदस्यता सक्रिय है
account.manage|Manage subscription|सदस्यता प्रबंधित करें
account.restore|Restore purchases|खरीदारी बहाल करें
account.privacy|Privacy and data|गोपनीयता और डेटा
account.history|Consent and scan history|अनुमति और स्कैन इतिहास
account.deleteSession|Delete server session|सर्वर सत्र हटाएँ
account.sessionDeleted|Server session deleted. A new anonymous one is created if you open plans again.|सर्वर सत्र हटा दिया गया। प्लान दोबारा खोलने पर नया गुमनाम सत्र बनेगा।
account.sessionFailed|Could not reach the server. Try again.|सर्वर से संपर्क नहीं हुआ। फिर कोशिश करें।
account.support|Support|सहायता
account.supportMissing|No support contact is configured in this build.|इस बिल्ड में कोई सहायता संपर्क सेट नहीं है।
account.policy|Privacy policy|गोपनीयता नीति
account.terms|Terms of use|उपयोग की शर्तें
privacy.title|What data goes where|कौन सा डेटा कहाँ जाता है
privacy.onDevice|Stays on your iPhone|आपके iPhone पर रहता है
privacy.onDeviceText|Files you check, their names and fingerprints, scan results, approvals and history.|आपकी जाँची फ़ाइलें, उनके नाम और फ़िंगरप्रिंट, परिणाम, अनुमतियाँ और इतिहास।
privacy.server|Sent to the Shieldly server|Shieldly सर्वर को भेजा जाता है
privacy.serverText|Only when you open Subscription plans: a request for the plan list with a random, anonymous session token. As with any web request, the server can see your IP address. No files or scan data.|केवल सदस्यता प्लान खोलने पर: एक यादृच्छिक, गुमनाम सत्र टोकन के साथ प्लान सूची का अनुरोध। किसी भी वेब अनुरोध की तरह सर्वर आपका IP पता देख सकता है। कोई फ़ाइल या स्कैन डेटा नहीं।
privacy.apple|Handled by Apple|Apple द्वारा संभाला जाता है
privacy.appleText|Purchases and payment details. Shieldly never sees your card.|खरीदारी और भुगतान विवरण। Shieldly आपका कार्ड कभी नहीं देखता।
privacy.limits|What Shieldly cannot do|Shieldly क्या नहीं कर सकता
privacy.limitsText|iOS does not let Shieldly look inside other apps, scan your whole iPhone, or block ads in other apps.|iOS Shieldly को अन्य ऐप्स के अंदर देखने, पूरे iPhone को स्कैन करने या अन्य ऐप्स के विज्ञापन रोकने नहीं देता।
'''

def escape(text):
    return text.replace('\\', '\\\\').replace('"', '\\"')

rows = [line.split('|') for line in S.strip().splitlines()]
assert all(len(r) == 3 and all(r) for r in rows), [r for r in rows if len(r) != 3]
assert len({r[0] for r in rows}) == len(rows), 'duplicate key'
root = Path(__file__).resolve().parent.parent / 'ios/Shieldly/Resources'
for column, lang in ((1, 'en'), (2, 'hi')):
    body = ''.join(f'"{r[0]}" = "{escape(r[column])}";\n' for r in rows)
    (root / f'{lang}.lproj/Localizable.strings').write_text(body, encoding='utf-8')
print(len(rows), 'strings written')
