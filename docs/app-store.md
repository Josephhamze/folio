# Folio on the App Store

What goes into App Store Connect for Folio on iPhone and iPad.

## Before the first upload

1. **Sign Xcode in.** In Xcode › Settings › Accounts, add the Apple Account of team PP6TZWTTLG. `./build.sh ios-release` then makes the Apple Distribution certificate and the App Store profile by itself.
2. **Make the app record.** In App Store Connect › Apps › New App, pick iOS, the name below, English (U.S.), the bundle ID `com.alphapms.folio` and the SKU `folio`. If the bundle ID isn't offered, register it under Certificates, Identifiers & Profiles › Identifiers first.
3. **Upload.** `./build.sh ios-release` archives the app and uploads it. Each build's number is the commit count, so it always goes up.
4. **Screenshots.** `./build.sh screenshots` takes them, into `build/app-store`: five for the 6.9-inch iPhone (1320 × 2868) and five for the 13-inch iPad (2064 × 2752). `icon/app-store.swift` then puts each in a drawn iPhone or iPad, under a headline on Folio's red, into `build/app-store/listing`, and those go on the listing. App Store Connect scales them down for the smaller sizes. The Screenshots workflow does it all on GitHub: run it from the Actions tab, or with `gh workflow run screenshots.yml`.

## TestFlight from GitHub

The TestFlight workflow uploads a build from one of GitHub's Macs, with no Mac of your own: run it from the Actions tab, or with `gh workflow run testflight.yml` (add `--ref <branch>` for a branch other than main). Once App Store Connect has processed a build, in 10 to 30 minutes, it reaches the internal testing group "Me" in the TestFlight app.

It signs and uploads with these repository secrets:

| Secret | Holds |
| --- | --- |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY` | An App Store Connect API key with Admin access, from Users and Access › Integrations; `ASC_KEY` is the `.p8` file's text. |
| `DIST_P12`, `DIST_P12_PASSWORD` | An Apple Distribution certificate with its private key, as a `.p12` in base64, and the `.p12`'s password. |
| `APP_STORE_PROFILE` | The App Store provisioning profile "Folio App Store", for `com.alphapms.folio` and that certificate, in base64. |

The key made the certificate and the profile through the App Store Connect API. They expire on 4 November 2027, and the workflow then fails at signing: make a new private key and certificate signing request with `openssl`, a certificate from them (`POST /v1/certificates`, type `DISTRIBUTION`), and a profile for it (`POST /v1/profiles`, type `IOS_APP_STORE`, named "Folio App Store"), then replace the three signing secrets.

## The listing

- **Name:** Folio: Mark Up & Sign PDFs
  - "Folio" alone is taken. The iTunes Search API found no app with this exact name in the US, UK or French store on 21 October 2026. App Store Connect has the last word, since it also knows names that are reserved but not yet live.
  - Other free names: "Folio: Sign & Mark Up PDFs", "Folio PDF: Sign & Mark Up", "Folio: Edit, Sign & Fill PDFs".
- **Subtitle:** Scan, annotate, fill in forms
- **Promotional text:** Scan paper into searchable PDFs, then mark up, sign and fill them in with a finger or Apple Pencil. Private by design: no account, no tracking and no subscription.
- **Keywords:** highlight,signature,editor,viewer,reader,document,notes,pencil,scan,scanner,text,contract,esign
- **Primary category:** Productivity. **Secondary:** Business.
- **Price:** Free.
- **Support URL:** https://github.com/Josephhamze/folio/issues
- **Marketing URL:** https://github.com/Josephhamze/folio
- **Privacy policy URL:** https://github.com/Josephhamze/folio/blob/main/PRIVACY.md
- **Copyright:** 2026 Alpha PMS FZCO
- **What's New** (1.0): First release on iPhone and iPad.
- **What's New** (1.0.1): Make Folio your default PDF app: the first time you open a document, Folio shows how in four short steps, so the PDFs you tap in Files open in Folio. Tools › Make Default PDF App shows the steps again at any time.

### Description

Folio is a PDF editor for iPhone and iPad. No account, no subscription, no ads.

SCAN
• Scan Document turns paper into a PDF with the camera. Folio outlines the page, takes it at up to 12 megapixels once you hold still, and straightens it into the paper's true shape.
• Clean white paper, even in shadow, with dark, sharp print: in colour, greyscale or black and white, or keep the photo as it is.
• Folio reads the words on your device while you scan the next page, in English, French, Chinese and many other languages, so you can search, select and copy them.
• Drag a page's corners, turn it or delete it before you save. Scan Pages adds scanned pages to any document.

MARK UP
• Highlight, underline and strike through text with a finger or Apple Pencil.
• Add notes, text boxes, rectangles, ovals, lines, arrows and freehand ink, in any colour.
• Tap Markup for the tools: all of them on iPad, and on iPhone the ones you use most, with the rest under More Tools. Tap a mark to select it, then drag it or delete it. A signature or note you place stays selected, ready to drag into place. Every change can be undone, and Done puts the tools away.

TEXT THAT MATCHES
• Tap with the Text Box tool and type. The text takes the font, size and colour of the nearest text on the page, so it looks typed into the document.
• Fix a line of text by typing over it.
• The Date tool types today's date beside the line you tap, in that line's font.

SIGN AND STAMP
• Tap Sign, at the foot of every document, then tap where your signature goes. Draw or type your signature and initials once, or take them from a photo.
• Drawn and typed ones are saved as vector outlines, so they stay sharp at any zoom and in other PDF apps.
• Photograph your company's stamp on white paper, and the Stamp tool places it like a rubber stamp, in its own colour.
• Add to Every Page puts your initials on each page of a contract, or the stamp on each page of an invoice, at once.

PAGES
• Create from Photos makes a PDF of the photos you choose, a page each, in the order you choose them.
• Organize Pages: drag pages into a new order, rotate them, insert blank pages or pages from PDFs, pictures and your photos, extract them into a file of their own, or delete them.
• Split a document into files of a few pages each.

SCANS, REDACTIONS AND PASSWORDS
• Recognize Text reads the words on scanned pages, in English, French, Chinese and many other languages, on your device, so Find finds them.
• Box what must go, then Apply Redactions: the words under the boxes are gone from the file, not just covered.
• Set the password that opens a file, change it or take it off, and restrict printing, copying and changes to whoever has a second password.
• Set a file's title, author, subject and keywords.
• Send the page you're on as a picture, for a chat app.

FILL IN FORMS
• Type into a PDF's form fields.

READ
• Thumbnails, bookmarks and every comment, in a column beside the page on iPad. Add, rename and delete bookmarks.
• Find counts the matches and steps through them.
• Each file reopens at the page you left it on. Folio saves your changes as you make them, and Done or Save saves them at once. Save a Copy puts a copy in any folder.
• Tools › Make Default PDF App shows how to have the PDFs you tap in Files open in Folio.
• Folio asks for a protected file's password, and respects its author's editing restrictions.

PRIVATE
• Folio collects nothing and makes no network connections. Your files stay where you keep them: on your device, in iCloud Drive or in any other Files location.

Folio's menus and buttons follow your device's language: English, French or Simplified Chinese.

On iPad, the keyboard works too: ⌘F finds, ⌘Z undoes and ⌘P prints.

Folio is free and open source, and there's a version for the Mac as well.

## App Store Connect's questions

- **App Privacy:** Data Not Collected.
- **Encryption:** none beyond Apple's own. `ITSAppUsesNonExemptEncryption` is `NO` in `iOS/Info.plist`, so builds don't ask.
- **Age rating:** None for every question, which gives 4+.
- **Content rights:** no third-party content.
- **Availability:** every country or region except China mainland (which needs an ICP filing), Russia and Belarus. The 27 EU countries also need the account's Digital Services Act trader status, set by the Account Holder or an Admin under Business › Agreements › Compliance › Digital Services Act › Complete Compliance Requirements. Without it, App Store Connect marks them TRADER_STATUS_NOT_PROVIDED and Folio isn't sold there.
- **iPhone and iPad apps on Apple Silicon Macs:** off, since the Mac has its own Folio.
- **App Review notes:** No sign-in. On the launch screen, tap Scan Document to scan paper into a PDF, or Create from Photos for a PDF of some photos; the Create Document tile among the files makes a blank PDF. Or open any PDF from Files.
