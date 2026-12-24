// The site's words in English. The others have the same keys in the same order, and the build stops where they don't.
export default {
  name: 'English', support: 'Support', code: 'Source code', privacy: 'Privacy', languages: 'Languages', licence: 'MIT licence', missing: 'There is no page here', back: 'Folio’s front page',
  mac: 'Download for Mac', ios: 'Get it for iPhone and iPad',
  needsMac: 'macOS 26 or later, on a Mac with Apple silicon. ', needsIos: 'iOS or iPadOS 26 or later. ',
  stores: 'The App Store doesn’t have Folio yet in the European Union or mainland China.',

  home: {
    title: 'Folio: a free PDF editor for Mac, iPhone and iPad',
    says: 'Fill in, sign, stamp, mark up, scan and redact PDFs on Mac, iPhone and iPad. What you type takes the page’s own font. Free and open source, with no account and no ads.',
    h1: 'Type on a PDF,|in its own type.',
    lead: 'Folio is a free PDF editor for Mac, iPhone and iPad. Fill in, sign, stamp, mark up, scan and redact, with no account, no ads, and nothing sent anywhere.',
    hint: 'Click or tap beside any line, then type', show: 'Show what Folio added',
    sheet: {
      about: 'A sample page, filled in with Folio', title: 'Harbor Street Community Garden', sub: 'Plot agreement for the 2027 season', ref: 'Ref. HS-2027-014',
      intro: 'The Garden Committee lends the gardener named below one raised bed, from 1 March to 30 November 2027.',
      fields: [['Gardener:', 'Maria Santos'], ['Bed:', '14, by the south gate'], ['Telephone:', '']], here: 'Type here',
      rules: ['1. Keep the bed planted and weeded, and clear it by 30 November.', '2. Water from the rain tanks first. The tap is for dry weeks.', '3. Compost goes in the three bays by the gate, nothing cooked.'],
      sums: [['Bed, 1.2 × 2.4 m', '$45.00'], ['Compost and water', '$12.00'], ['Shed key, returned on leaving', '$10.00']], total: ['To pay by 1 March', 'Paid 24 December', '$67.00'],
      signed: ['Signed:', 'The signature of Maria Santos'], date: ['Date:', '12/24/2026'], stamp: 'The garden’s round blue stamp',
    },
    window: ['Opens a PDF where it lives', 'Folio works on the file in the folder you keep it in, on your device or in iCloud Drive, and saves it back there. No import, no upload. It’s built on Apple’s own PDF engine, the one behind Preview, with Apple’s own controls.', 'Folio with a plot agreement open, filled in, signed and stamped'],
    sign: ['Sign once, then just tap', 'Draw your signature, type it, or take it from a photo. Folio keeps it on your device and places it where you tap. Drawn or typed, it stays sharp at any size. Add to Every Page puts your initials on a whole contract at once.', 'Folio’s signature pad on iPhone, with a name typed in script'],
    stamp: ['Your company’s stamp too', 'Photograph a stamp on white paper. Folio lifts the ink off the paper, keeps its colour, and places it like the rubber one.'],
    scan: ['Paper in, searchable PDF out', 'Hold your iPhone or iPad over a page. Folio finds the edges, takes the picture once you’re still, straightens the page to its true shape and clears the shadows. It reads the words too, so you can search, select and copy them. On the Mac, your iPhone scans straight into the file.'],
    redact: ['Redacted means gone', 'Draw a box over what must go, then choose Apply Redactions. Folio makes the page again with black in its place, and the words under it leave the file.', ['The deposit of ', ' was paid by ', ' on 24 December.'], 'Select that line and copy it: there’s nothing under the black here either.', 'blacked out'],
    pages: ['Every page where you want it', 'Organize Pages lays the file out as a grid. Drag pages into order, turn them, take some out into a file of their own, or bring in pages from other PDFs, pictures and scans.', 'Folio’s Organize Pages on iPad: a grid of twelve pages'],
    jobs: [['Combine Files, on the Mac', 'Several PDFs and pictures become one, with a bookmark for each.'], ['Split', 'A long file becomes several, numbered in order.'], ['Reduce File Size', 'A heavy scan becomes light enough to send over mobile data.']],
    read: ['Easier on the eyes at night', 'Dark Pages turns the paper dark and the words light. Find lists every match with the words around it. Add bookmarks of your own, and each file opens again on the page where you stopped.', 'Folio on the Mac at night: a dark page, with a list of the matches Find found beside it'],
    offline: ['Folio never goes online', 'It makes no network connection at all: no account, no ads, no tracking. Your files, your signature and the words it reads from scans stay on your device. The code is public, so anyone can check.', 'Read the code'],
    get: ['Get Folio', 'Free, with no in-app purchases.', 'Open Folio.dmg and drag Folio to Applications. Apple has checked it, so it opens like any other app.'],
  },

  news: {
    title: 'New in 1.2',
    all: ['Coming to iPhone and iPad first, then the Mac', ['Pull a mark by its corner to resize it, and change its colour or thickness whenever you like.', 'Text boxes hold several lines, and pen strokes come out smooth.', 'Each tool remembers its own colour and thickness.', 'Bookmarks of your own, a list of everything Find finds, and Dark Pages.', 'Flatten Marks makes marks and filled-in fields part of the page.', 'Reduce File Size makes a scan light enough to send.']],
    mac: ['Coming to the Mac as well', ['Combine Files makes one PDF of several.', 'Stamps, dates, signatures from a photo, and initials on every page at once.', 'Organize Pages, splitting, passwords and redaction.', 'Recognize Text makes scans searchable, and your iPhone scans straight into a file.', 'French and Chinese.']],
  },

  update: {
    title: 'Folio updates', says: 'The latest version of Folio, and what’s new in it.',
    latest: 'Folio {new} is the latest version', same: 'You have the latest Folio, {new}', old: 'Folio {new} is out. You have {yours}.',
    how: 'On the Mac, download Folio, open it, and drag it to Applications over the old one. Your signature and settings stay. On iPhone and iPad, the App Store updates it.',
  },

  help: {
    title: 'Folio support', says: 'Answers about opening, marking up, signing and saving PDFs with Folio on Mac, iPhone and iPad.',
    lead: 'What people ask most. If yours isn’t here, <a href="https://github.com/Josephhamze/folio/issues">ask on GitHub</a>.',
    groups: [
      ['Opening files', [
        ['How do I make Folio open my PDFs?', 'On the Mac, Folio’s Home window offers it. Or select a PDF in Finder, choose File › Get Info, pick Folio under Open With, and click Change All.', 'On iPhone and iPad, touch and hold a PDF in Files, choose Get Info, choose Folio next to Always Open With, then Always Open PDF Document Files.'],
        ['My Mac says “Apple could not verify” a PDF', 'That is macOS being careful with a downloaded PDF that was set to open in an app other than your usual one. The file and Folio are fine. Right-click the PDF and choose Open With › Folio, or make Folio your default PDF app.'],
        ['How do passwords work?', 'Folio asks for a file’s password in the window. Tools › Password sets one, changes it or takes it off, once the file is saved. Nobody can recover a password that is lost, Folio included.'],
      ]],
      ['Marks and text', [
        ['How do I move, resize or delete a mark?', 'Pick Select, then the mark. Drag it to move it, pull a corner to resize it, and use the colour button for its colour and thickness. The trash button, or the Delete key, removes it. Everything can be undone.'],
        ['How do I change the font or size of what I typed?', 'Folio takes them from the nearest text on the page. Pull a corner of the text box to make the words larger or smaller. On the Mac, ⌘T opens the fonts.'],
        ['Can I change words already in the PDF?', 'Yes, with Edit Text: Folio covers the line and types yours over it. The old words stay in the file underneath. To take words out for good, use Redact, then Apply Redactions.'],
        ['Can others move or delete my marks?', 'Yes, in most PDF apps. Tools › Flatten Marks makes marks and filled-in fields part of the page, so nobody can. Notes stay as they are. Keep a copy first if you may want to change them later.'],
      ]],
      ['Saving, sending and scans', [
        ['When is my file saved?', 'On iPhone and iPad, as you work. On the Mac, when you press ⌘S; closing a file with unsaved changes asks first.'],
        ['The file is too big to send', 'Tools › Reduce File Size makes a scan’s pictures lighter, and shows the size before and after. Save a copy first if you need the full quality too.'],
        ['Can I search a scan?', 'Tools › Recognize Text reads the pages on your device, in English, French, Chinese and many other languages. Then Find finds the words, and you can select and copy them.'],
      ]],
      ['The app', [
        ['How do I update Folio?', 'On the Mac, choose Folio › Check for Updates. It opens a page here that says whether yours is the latest. Folio 1.1 and earlier have no such item: download Folio again from this site and replace the old copy. On iPhone and iPad, the App Store updates it.'],
        ['How do I change its language?', 'Folio follows your device: English, French or Simplified Chinese. To change Folio alone, on the Mac use System Settings › General › Language & Region › Applications; on iPhone and iPad, Settings › Apps › Folio › Language.'],
        ['Why isn’t Folio in my App Store?', 'Folio isn’t on the App Store yet in the European Union, mainland China, Russia or Belarus. The Mac version downloads from this site in every country.'],
      ]],
    ],
    keys: ['Keys', [['V', 'Select'], ['H', 'Highlight'], ['T', 'Text Box'], ['S', 'Sign'], ['C', 'Stamp'], ['D', 'Date'], ['X', 'Redact'], ['⌘F', 'Find'], ['⌘D', 'Add Bookmark'], ['⌥⌘O', 'Organize Pages'], ['⌘[ ⌘]', 'Back and Forward'], ['⌘T', 'Fonts']], 'On the Mac. Those with ⌘ also work on an iPad with a keyboard, except ⌘T.'],
  },

  policy: {
    title: 'Privacy', says: 'Folio collects nothing about you, on the Mac, iPhone or iPad.', date: 'Last updated 24 December 2026.',
    parts: [
      ['Your files stay where you keep them', 'Folio opens and saves PDFs in place, in the folders, iCloud Drive or other locations you choose, and sends them nowhere. A file leaves your device only when you share it, and only to where you send it.'],
      ['Your signatures stay on your device', 'Your signature, initials and stamp, and the page each file was left on, are kept in Folio’s own settings on your device. When you take a signature or stamp from a picture, Folio sees only the picture you choose, and keeps only the ink it lifts from it.'],
      ['The camera only scans', 'On iPhone and iPad, Folio uses the camera only while you scan pages, and keeps only the pages you scan, in the document you scan them into.'],
      ['Text recognition runs on your device', 'Recognize Text reads your pages with the system’s own text recognition, on your device. Nothing is sent anywhere to be read.'],
      ['No network', 'Folio makes no network connections of its own: no account, no analytics, no ads and no tracking. On the Mac, Check for Updates and Folio Help open a page of this site in your browser. The address of the first carries Folio’s version number, and nothing else.'],
      ['This site', 'It sets no cookies and runs no analytics. Cloudflare, which delivers it, sees the network address of whoever asks for a page, as any host does.'],
    ],
    ask: 'Questions go to <a href="https://github.com/Josephhamze/folio/issues">Folio’s issues on GitHub</a>.',
  },
}
