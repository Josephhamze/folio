<p align="center">
  <img src="icon/logo.png" width="128" alt="">
</p>

<h1 align="center">Folio</h1>

<p align="center">
  A native PDF viewer and editor for the Mac, iPhone and iPad, built on PDFKit, the engine behind Preview.<br>
  Free and open source. No account, no subscription.<br>
  <a href="https://folio.alpha-pms.com">folio.alpha-pms.com</a>
</p>

<p align="center">
  <a href="https://github.com/Josephhamze/folio/releases/latest/download/Folio.dmg"><img src="https://img.shields.io/badge/Download-Folio.dmg-2ea44f?logo=apple&logoColor=white" alt="Download Folio.dmg"></a>
  <a href="https://apps.apple.com/app/id6830885527"><img src="https://img.shields.io/badge/App_Store-iPhone_%26_iPad-0D96F6?logo=appstore&logoColor=white" alt="Folio on the App Store, for iPhone and iPad"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=apple&logoColor=white" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20PDFKit-F05138?logo=swift&logoColor=white" alt="Swift, SwiftUI and PDFKit">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

![Folio on the Mac: a garden plot's agreement filled in, highlighted, signed, dated and stamped, with its pages in the sidebar](docs/screenshot.png)

## Features

- **Home.** Folio opens on your recent files, shown as thumbnails. Click one to open it, or drop a PDF on the window. Each file reopens at the page you left it on.
- **Read.** The sidebar shows thumbnails, bookmarks and every comment. View one page, a continuous scroll or two pages side by side, zoom with a pinch or ⌘ and the scroll wheel, and switch to a full-screen Read Mode. Type a page number in the toolbar to go to it, and use View › Back and Forward (⌘[ and ⌘]) to follow links there and back. Dark Pages, in the View menu on the Mac and the Tools menu on iPhone and iPad, shows pages light on dark for reading at night, and leaves the file as it is. Pages › Add Bookmark (⌘D), or the button under the bookmarks, bookmarks the page in view; right-click a bookmark, or press it on iPhone and iPad, to rename or delete it.
- **Find.** Find counts the matches and steps through them. It lists them too, each with the words around it and its page: in the sidebar on the Mac and iPad, and from the button beside the count on iPhone. Click one to go to it.
- **Mark up.** Highlight, underline, strike through, add notes and text boxes, and draw rectangles, ovals, lines, arrows and freehand ink, in any colour and, for shapes and the pen, five thicknesses. Each tool keeps its own for next time. Select a mark to drag it, pull a corner to resize it or an end to move a line's, nudge it with the arrow keys, change its colour or thickness, or delete it with the Delete key or the trash in the tool bar. Right-click any mark to delete it, whatever the tool. A signature, note or text box you place stays selected, ready to drag into place. Single keys pick the tools: V Select, H Highlight, T Text Box, S Sign, C Stamp, D Date. Each tool's tooltip shows its key.
- **Text that matches.** Click with the Text Box tool and type. The text takes the font, size and colour of the nearest text on the page. Beside a line, it sits on that line, so it looks typed into the document. Return starts a new line, and pulling a corner of the box makes its words bigger or smaller. On the Mac, Show Fonts (⌘T) changes a box's font and size.
- **Sign.** Draw or type your signature and initials once, or take them from a photo or scan. Then place them with a click, or drag a box to size them. Drawn and typed ones are saved as vector outlines, so they stay sharp at any zoom and in other PDF apps.
- **Stamp and date.** Photograph your company's stamp printed on white paper, and the Stamp tool places it like a rubber stamp: Folio lifts the ink off the paper and keeps its colour. The Date tool types today's date beside the line you click, in that line's font.
- **Every page at once.** Select a mark and choose Add to Every Page, in the tool bar or the mark's menu, to put a copy at the same place on every page: your initials on each page of a contract, or the stamp on each page of an invoice.
- **Scans you can search.** Tools › Recognize Text reads the words on scanned pages, in English, French, Chinese and many other languages, on your device. Find then finds them, and you can select and copy them. The pages look as they did. Pages scanned in Folio have their words read as they go in.
- **Marks that stay put.** Tools › Flatten Marks makes the marks and filled form fields part of the pages, so nobody can move your signature or take it off. Notes, links and bookmarks stay as they are.
- **Organize pages.** Organize Pages (⌥⌘O), in the window's bar or the Pages menu, shows the pages as a grid. Select them with a click, ⌘ or ⇧ click for more (a tap on iPhone and iPad), and drag them into a new order. Rotate them (⌘L, ⌘R), insert a blank page or pages from PDFs and pictures, extract them into a file of their own, or delete them. Out of the grid, the Pages menu does the same to the page in view. Split… there splits the document into files of a few pages each, in a folder you choose, named after it and numbered; a protected file's pieces keep its password. On the Mac, File › Combine Files… makes one PDF of several PDFs and pictures, in the order of their names, with a bookmark for each.
- **Scan paper.** On iPhone and iPad, Scan Document, on the launch screen, scans paper into a new PDF with Folio's own scanner. It outlines the page it sees and takes it, at up to 12 megapixels, enough for 300 dpi, once it's held still. It straightens the page into the paper's true shape, worked out from the camera's slant, so an A4 page comes out A4. It evens out the light so the paper is white even in shadow, and darkens and sharpens the print, in colour, greyscale or black and white, or it keeps the photo as it is. It reads the words while you scan the next page, so Find finds them and you can select and copy them. Before you save, you can drag a page's corners, turn it or delete it. Insert Pages › Scan Pages…, in Organize Pages, adds scanned pages to a document. On the Mac, File › Import from iPhone or iPad › Scan Documents does the same with your iPhone.
- **Send a page as a picture.** Tools › Send Page as Picture shares the page you're on, with its marks, as a picture, for a chat app where a picture shows at once and a PDF is a file to download.
- **Redact.** Box what must go with the Redact tool (X), then choose Tools › Apply Redactions. Each marked page becomes a picture of itself with the boxes blacked out, so the words under them are gone from the file, not just covered. Folio reads the rest of the page back, so it can still be found, and drops any mark over a box.
- **Smaller files.** Tools › Reduce File Size makes a scanned contract light enough to send over mobile data. The Mac keeps every picture as JPEG at 144 dpi. iPhone and iPad keep each page that is only pictures, as a scan is, as one JPEG at 150 dpi, with its words still there to find. Folio shows the size before and after, and keeps a file's password.
- **Fill in forms.** You can also fix a line of text by typing over it. The original text stays underneath in the file, and Folio tells you so.
- **Protected files.** Folio asks for a file's password in the window. It respects an author's restrictions until you enter the permissions password, and saving keeps the file encrypted. Tools › Password… sets the password that opens a file, changes it, or takes it off, once the file is saved. It can also restrict printing, copying and changes to whoever has a second, permissions password; apps that respect restrictions ask for it, though not every app does.
- **Properties.** Tools › Properties… sets the title, author, subject and keywords a file keeps about itself, which other apps and searches show.
- **Save.** Your changes stay out of the file until you save them with ⌘S. Closing or quitting with unsaved changes asks whether to save them. File › Save As… (⌥⇧⌘S) saves the document under a new name, and you keep working in the new file.
- **Undo.** Every change can be undone and redone.
- **iPhone and iPad.** A document opens to read, with Pages, Find, the page number, Markup and Sign at its foot. Sign asks for your signature the first time, then places it where you tap. Markup shows every tool on iPad, and on iPhone the ones used most, with the rest under More Tools; Done puts them away. Out of Markup, the Tools menu has Undo and Redo. Folio saves your changes as you make them, and Done or Tools › Save saves them at once; Tools › Save a Copy… saves a copy in a folder you choose. Create from Photos, on the launch screen, makes a PDF of the photos you choose, a page each, in the order you choose them, and Insert Pages › Insert from Photos…, in Organize Pages, adds photos to a document. As the first document opens, Folio offers once to have the PDFs you tap in Files open in Folio, in four steps, and Tools › Make Default PDF App shows them again.
- **English, French and Chinese.** Folio's menus, buttons and messages follow your device's language: English, French or Simplified Chinese. On the Mac, System Settings › General › Language & Region › Applications sets Folio's language alone, and on iPhone and iPad, Settings › Apps › Folio › Language does.
- **Print**, and open PDFs from Finder. Folio asks once to be your default PDF app, and Home offers it while it isn't.
- **Offline.** Folio makes no network connections of its own. On the Mac, Folio › Check for Updates… opens a page of [its website](https://folio.alpha-pms.com) that says whether there's a newer version, and Help › Folio Help opens its [support page](https://folio.alpha-pms.com/support).

## Install

On iPhone and iPad, get Folio from the [App Store](https://apps.apple.com/app/id6830885527). It needs iOS or iPadOS 26 or later.

On the Mac, [download Folio.dmg](https://github.com/Josephhamze/folio/releases/latest/download/Folio.dmg), open it and drag Folio to Applications. You need macOS 26 or later on an Apple Silicon Mac. Folio is signed and notarised by Apple, so it opens like any other app.

To build the Mac app yourself instead, you need Xcode:

```sh
git clone https://github.com/Josephhamze/folio.git
cd folio
./build.sh run
```

This builds and signs `build/Folio.app`, then opens it. To keep Folio, copy `build/Folio.app` to `/Applications`.

## Development

- `swift test` runs the tests.
- `./build.sh` builds the app without opening it. It signs the app with your Apple Development certificate if you have one, and ad hoc if you don't.
- `./build.sh dmg` makes `build/Folio.dmg` for a release, signed with your Developer ID and notarised. It needs a notarytool keychain profile named `notary`. Finder lays out the dmg's window, so macOS asks once to let your terminal control Finder.
- `./build.sh ios` builds the iPhone and iPad app and runs it in the simulator, on an iPhone 17 Pro. It needs XcodeGen: `brew install xcodegen`.
- `./build.sh ios-test` runs the iOS tests, on an iPhone 17 Pro and an iPad Pro 13-inch simulator. Give it a test's name to run only that one, such as `./build.sh ios-test FolioTouchTests`.
- GitHub runs the Mac and iOS tests on every push, and keeps the iOS tests' screenshots with each run.
- `./build.sh screenshots` takes the App Store's screenshots, into `build/app-store`, and frames them for the listing, into `build/app-store/listing`. The Screenshots workflow does the same on GitHub.
- `./build.sh ios-release` uploads a build to App Store Connect, and the TestFlight workflow does the same from GitHub. [`docs/app-store.md`](docs/app-store.md) has the one-time setup and the listing.
- `swift icon/icon.swift` draws the icon and the dmg window's background from code, into `icon/Folio.icns`, `icon/logo.png` and `icon/dmg.png`.
- [`site`](site) is Folio's website, in English, French and Chinese: `node site/build.mjs` makes its pages from [`site/words`](site/words), with the version in `Info.plist`, and `npx wrangler dev`, from `site`, shows them. Cloudflare publishes them on each push to main that changes `site` or `Info.plist`, so change the version there only once its dmg is ready.
- The design and the build plan are in [`docs/superpowers`](docs/superpowers).
- [`Localization`](Localization) has Folio's French and Chinese, each line a translation of Folio's English. Words added to Folio need a line in both, and `swift test` checks that the two tables match each other, the code and the numbers and names each line takes.

## License

[MIT](LICENSE) © 2026 Joseph Hamze
