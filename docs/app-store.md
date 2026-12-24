# Folio on the App Store

What goes into App Store Connect for Folio on iPhone and iPad.

## Before the first upload

1. **Sign Xcode in.** In Xcode › Settings › Accounts, add the Apple Account of team PP6TZWTTLG. `./build.sh ios-release` then makes the Apple Distribution certificate and the App Store profile by itself.
2. **Make the app record.** In App Store Connect › Apps › New App, pick iOS, the name below, English (U.S.), the bundle ID `com.alphapms.folio` and the SKU `folio`. If the bundle ID isn't offered, register it under Certificates, Identifiers & Profiles › Identifiers first.
3. **Upload.** `./build.sh ios-release` archives the app and uploads it. Each build's number is the commit count, so it always goes up.
4. **Screenshots.** `./build.sh screenshots` takes them, into `build/app-store`: five for the 6.9-inch iPhone (1320 × 2868) and five for the 13-inch iPad (2064 × 2752). `icon/app-store.swift` then puts each in a drawn iPhone or iPad, under a headline on Folio's red, into `build/app-store/listing`, and those go on the listing. App Store Connect scales them down for the smaller sizes. The Screenshots workflow does it all on GitHub: run it from the Actions tab, or with `gh workflow run screenshots.yml`. For 1.2, five more were put in the same frames, each in English, French and Chinese: Mark up any PDF, Sign in seconds, Find every word, Put pages in order and Read at night. Their pictures were taken by hand, of a garden plot's agreement written in each language. The English listing shows them first, then the workflow's PDFs from photos and Keep it private.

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
- **Support URL:** https://folio.alpha-pms.com/support
- **Marketing URL:** https://folio.alpha-pms.com
- **Privacy policy URL:** https://folio.alpha-pms.com/privacy
- **Copyright:** 2026 Alpha PMS FZCO
- **What's New** (1.0): First release on iPhone and iPad.
- **What's New** (1.0.1): Make Folio your default PDF app: the first time you open a document, Folio shows how in four short steps, so the PDFs you tap in Files open in Folio. Tools › Make Default PDF App shows the steps again at any time.

French and Chinese have a listing of their own below, with the same words. Their three addresses are the English ones with `/fr` or `/zh` after the site's name, and their screenshots show Folio in their own language.

### What's New in 1.2

• Pull a mark by its corner to resize it, and change its colour or thickness whenever you like. Each tool keeps its own for next time.
• Text boxes hold several lines, and the pen draws smooth curves.
• Find lists every match with the words around it. Tap one to go to it.
• Dark Pages shows pages light on dark, for reading at night.
• Add bookmarks of your own.
• Flatten Marks makes marks and filled-in fields part of the page, so nobody can move or remove them. Notes stay as they are.
• Reduce File Size makes a heavy scan light enough to send.

FIXED
• Typed words keep their font, and lines their thickness, once saved on iOS 27.
• Signatures, stamps and typed words sit upright on turned pages.
• Links on pages inserted from another file lead where they should.
• Folio stays on your page when pages are added, moved or deleted.
• The pen keeps a stroke drawn straight after a dot, as in an i.
• A document's name can be read in dark mode.
• Find finds Chinese words in PDFs made on a Mac or iPhone.

### Description

Folio is a PDF editor for iPhone and iPad. No account, no subscription, no ads.

TEXT THAT MATCHES
• Tap with the Text Box tool and type. Your words take the font, size and colour of the nearest text on the page, so they look typed into the document.
• The Date tool types today's date beside the line you tap, in that line's font.
• Fix a line of text by typing over it, and fill in a PDF's form fields.

SIGN AND STAMP
• Tap Sign, at the foot of every document, then tap where your signature goes. Draw or type your signature and initials once, or take them from a photo.
• Drawn and typed ones are saved as vector outlines, so they stay sharp at any zoom and in other PDF apps.
• Photograph your company's stamp on white paper, and the Stamp tool places it like a rubber stamp, in its own colour.
• Add to Every Page puts your initials on each page of a contract, or the stamp on each page of an invoice, at once.
• Flatten Marks makes them part of the page, so nobody can move or remove them.

MARK UP
• Highlight, underline and strike through text with a finger or Apple Pencil.
• Add notes, text boxes, rectangles, ovals, lines, arrows and smooth freehand ink, in any colour and five thicknesses.
• Tap a mark to select it, then drag it, pull a corner to resize it, change its colour or delete it. Every change can be undone.

SCAN
• Scan Document turns paper into a PDF with the camera. Folio outlines the page, takes it at up to 12 megapixels once you hold still, and straightens it into the paper's true shape.
• Clean white paper, even in shadow, with dark, sharp print: in colour, greyscale or black and white, or keep the photo as it is.
• Folio reads the words on your device, in English, French, Chinese and many other languages, so you can search, select and copy them. Recognize Text does the same for a scan you were sent.
• Reduce File Size makes a heavy scan light enough to send over mobile data.

PAGES
• Create from Photos makes a PDF of the photos you choose, a page each, in the order you choose them.
• Organize Pages: drag pages into a new order, rotate them, insert blank pages or pages from PDFs, pictures and your photos, extract them into a file of their own, or delete them.
• Split a document into files of a few pages each.

REDACT AND PROTECT
• Box what must go, then Apply Redactions: the words under the boxes are gone from the file, not just covered.
• Set the password that opens a file, change it or take it off, and restrict printing, copying and changes to whoever has a second password.

READ
• Thumbnails, bookmarks and every comment, in a column beside the page on iPad. Add bookmarks of your own.
• Find lists every match with the words around it.
• Dark Pages shows pages light on dark, for reading at night.
• Each file reopens at the page you left it on. Folio saves your changes as you make them, and Save a Copy puts a copy in any folder.
• Send the page you're on as a picture, for a chat app.
• Tools › Make Default PDF App shows how to have the PDFs you tap in Files open in Folio.

PRIVATE
• Folio collects nothing and makes no network connections. Your files stay where you keep them: on your device, in iCloud Drive or in any other Files location.

Folio's menus and buttons follow your device's language: English, French or Simplified Chinese. On iPad, the keyboard works too: ⌘F finds, ⌘Z undoes and ⌘P prints.

Folio is free and open source, and there's a version for the Mac as well.

## The listing in French

- **Name:** Folio : annoter, signer un PDF
- **Subtitle:** Numériser, remplir, caviarder
- **Promotional text:** Transformez vos papiers en PDF où chercher du texte, puis annotez, signez et remplissez-les au doigt ou à l’Apple Pencil. Sans compte, sans suivi et sans abonnement.
- **Keywords:** signature,éditeur,lecteur,document,scanner,scan,formulaire,tampon,contrat,surligner,notes,stylet

### What's New in 1.2, in French

• Tirez une annotation par un coin pour changer sa taille, et changez sa couleur ou son épaisseur quand vous voulez. Chaque outil garde les siennes pour la fois suivante.
• Les zones de texte prennent plusieurs lignes, et le stylo trace des courbes lisses.
• Rechercher donne la liste des résultats, chacun avec les mots qui l’entourent. Touchez-en un pour y aller.
• Pages sombres affiche le texte clair sur fond sombre, pour lire le soir.
• Ajoutez vos propres signets.
• Aplatir les annotations les intègre à la page, avec les champs remplis : personne ne peut plus les déplacer ni les retirer. Les notes restent telles quelles.
• Réduire la taille du fichier rend une numérisation lourde assez légère pour l’envoyer.

CORRIGÉ
• Les mots saisis gardent leur police, et les traits leur épaisseur, une fois enregistrés sous iOS 27.
• Signatures, tampons et mots saisis restent droits sur les pages tournées.
• Les liens des pages insérées d’un autre fichier mènent au bon endroit.
• Folio reste sur la page affichée quand vous ajoutez, déplacez ou supprimez des pages.
• Le stylo garde le trait tracé juste après un point, comme pour un i.
• Le nom du document se lit en mode sombre.
• Rechercher trouve les mots chinois des PDF créés sur Mac ou iPhone.

### Description in French

Folio est un éditeur de PDF pour iPhone et iPad. Sans compte, sans abonnement, sans publicité.

UN TEXTE ASSORTI
• Touchez la page avec l’outil Zone de texte et écrivez. Vos mots prennent la police, la taille et la couleur du texte voisin : on les croirait écrits avec le document.
• L’outil Date écrit la date du jour à côté de la ligne touchée, dans sa police.
• Corrigez une ligne en écrivant par-dessus, et remplissez les champs d’un formulaire.

SIGNER ET TAMPONNER
• Touchez Signer, au bas de chaque document, puis l’endroit où va votre signature. Dessinez ou saisissez une seule fois votre signature et vos initiales, ou récupérez-les sur une photo.
• Dessinées ou saisies, elles sont enregistrées en tracés vectoriels, nets à toutes les tailles et dans les autres apps.
• Photographiez le tampon de votre entreprise sur du papier blanc : l’outil Tampon le pose comme un vrai, dans sa couleur.
• Ajouter à toutes les pages met d’un coup vos initiales sur chaque page d’un contrat, ou le tampon sur chaque page d’une facture.
• Aplatir les annotations les intègre à la page : personne ne peut plus les déplacer ni les retirer.

ANNOTER
• Surlignez, soulignez et barrez du texte au doigt ou à l’Apple Pencil.
• Ajoutez des notes, des zones de texte, des rectangles, des ovales, des lignes, des flèches et des traits à main levée, dans toutes les couleurs et cinq épaisseurs.
• Touchez une annotation pour la déplacer, tirez un coin pour changer sa taille, changez sa couleur ou supprimez-la. Tout peut être annulé.

NUMÉRISER
• Numériser un document fait un PDF d’une feuille de papier. Folio en trouve les bords, la photographie, jusqu’à 12 mégapixels, dès que vous ne bougez plus, et lui rend sa vraie forme.
• Un papier blanc même à l’ombre, un texte net et foncé : en couleur, en niveaux de gris, en noir et blanc, ou la photo telle quelle.
• Folio lit les mots sur votre appareil, en français, en anglais, en chinois et dans bien d’autres langues : vous pouvez les rechercher et les copier. Reconnaître le texte fait de même pour une numérisation reçue.
• Réduire la taille du fichier rend une numérisation lourde assez légère pour être envoyée en données mobiles.

PAGES
• Créer à partir de photos fait un PDF des photos choisies, une par page, dans l’ordre choisi.
• Organiser les pages : déplacez-les, tournez-les, insérez des pages blanches ou venues de PDF, d’images et de photos, sortez-en dans un fichier à part ou supprimez-les.
• Scindez un document en fichiers de quelques pages.

CAVIARDER ET PROTÉGER
• Encadrez ce qui doit disparaître, puis Appliquer les caviardages : les mots sous les cadres quittent le fichier, ils ne sont pas seulement cachés.
• Choisissez, changez ou retirez le mot de passe qui ouvre un fichier, et réservez l’impression, la copie et les modifications à qui possède un second mot de passe.

LIRE
• Vignettes, signets et commentaires, dans une colonne à côté de la page sur iPad. Ajoutez vos propres signets.
• Rechercher donne la liste des résultats, chacun avec les mots qui l’entourent.
• Pages sombres affiche le texte clair sur fond sombre, pour lire le soir.
• Chaque fichier se rouvre à la page où vous l’aviez laissé. Folio enregistre au fur et à mesure, et Enregistrer une copie en met une dans le dossier de votre choix.
• Envoyez la page affichée sous forme d’image, pour une messagerie.
• Outils › Définir comme app PDF par défaut montre comment ouvrir dans Folio les PDF touchés dans Fichiers.

CONFIDENTIEL
• Folio ne recueille rien et n’établit aucune connexion. Vos fichiers restent où vous les gardez : sur votre appareil, dans iCloud Drive ou ailleurs dans Fichiers.

Folio parle français, anglais et chinois simplifié, selon la langue de votre appareil. Sur iPad, le clavier sert aussi : ⌘F recherche, ⌘Z annule et ⌘P imprime.

Folio est gratuit et open source, et il existe aussi sur Mac.

## The listing in Chinese

- **Name:** Folio：PDF 标注与签名
- **Subtitle:** 扫描、填写、盖章、涂黑
- **Promotional text:** 把纸张扫描成可以查找文字的 PDF，再用手指或 Apple Pencil 标注、签名和填写。没有账户，没有跟踪，无需订阅。
- **Keywords:** 编辑,编辑器,签字,电子签名,印章,扫描仪,文字识别,表单,合同,高亮,批注,阅读器,文档,拆分,密码,照片

### What's New in 1.2, in Chinese

• 拖动标记的角即可调整大小，颜色和粗细随时可改。每种工具都会记住自己的设置。
• 文本框可以输入多行，画笔线条更平滑。
• “查找”会列出每一处结果和前后的文字，点一下即可跳转。
• “深色页面”让纸张变暗、文字变亮，适合夜间阅读。
• 可以添加自己的书签。
• “拼合标记”把标记和填好的表单变成页面的一部分，别人无法移动或删除。附注保持不变。
• “减小文件大小”让很大的扫描件也便于发送。

修复
• 在 iOS 27 上存储后，输入的文字保留字体，线条保留粗细。
• 在旋转过的页面上，签名、印章和输入的文字保持正向。
• 从其他文件插入的页面，链接会跳转到正确的位置。
• 添加、移动或删除页面后，仍停留在当前页面。
• 用画笔点一下后立刻接着写，笔画不再丢失。
• 深色模式下可以看清文稿名称。
• 在 Mac 或 iPhone 上生成的 PDF 里，“查找”能找到“工具”“日期”等常用词。

### Description in Chinese

Folio 是适用于 iPhone 和 iPad 的 PDF 编辑器。无需账户，无需订阅，没有广告。

与原文一致的文字
• 选择“文本框”工具，点一下页面就能打字。文字会采用旁边文字的字体、大小和颜色，看起来就像原本写在文件里。
• “日期”工具会在你点的那一行旁边写上当天日期，字体与该行相同。
• 可以直接在一行文字上改写，也可以填写 PDF 表单。

签名与盖章
• 点文稿底部的“签名”，再点要签名的位置。签名和姓名缩写只需手写或键入一次，也可以从照片中提取。
• 手写和键入的签名以矢量轮廓存储，放多大都清晰，在其他 PDF 应用里也一样。
• 把公司印章盖在白纸上拍张照，“印章”工具就能像盖真章一样放到页面上，颜色不变。
• “添加到每一页”可以一次给合同的每一页签上姓名缩写，或给发票的每一页盖章。
• “拼合标记”把标记变成页面的一部分，别人无法移动或删除。

标注
• 用手指或 Apple Pencil 给文字加高亮、下划线和删除线。
• 添加附注、文本框、矩形、椭圆、直线、箭头和手绘线条，颜色任选，粗细五种。
• 点一下标记即可拖动，拖动它的角可以调整大小，也可以换颜色或删除。每一步都能撤销。

扫描
• “扫描文稿”用相机把纸张变成 PDF。Folio 会找到纸边，等你拿稳后自动拍摄，最高 1200 万像素，并把页面拉正成纸张的真实形状。
• 即使有阴影，纸也是白的，字迹清晰浓黑。可选彩色、灰度或黑白，也可以保留原照片。
• Folio 在设备上识别文字，支持中文、英文、法文等多种语言，可以查找、选择和拷贝。收到的扫描件，用“识别文本”也能做到。
• “减小文件大小”让很大的扫描件用移动数据也能发送。

页面
• “从照片创建”把所选照片做成 PDF，每张一页，按你选择的顺序排列。
• “整理页面”：拖动调整顺序、旋转、插入空白页，或插入来自 PDF、图片和照片的页面，提取成单独的文件，或者删除。
• 把一个文稿拆分成几个文件。

涂黑与保护
• 框住要去掉的内容，再选“应用涂黑”：下面的文字会从文件里消失，而不只是被遮住。
• 设置、更改或移除打开文件的密码，也可以限制打印、拷贝和更改，只有知道第二个密码的人才能操作。

阅读
• 缩略图、书签和所有批注，在 iPad 上显示在页面旁边。可以添加自己的书签。
• “查找”会列出每一处结果和前后的文字。
• “深色页面”让纸张变暗、文字变亮，适合夜间阅读。
• 每个文件都会回到上次看的那一页。Folio 随时存储更改，“存储副本”可以把副本放到任何文件夹。
• 把当前页面作为图片发送到聊天应用。
• “工具”›“设为默认 PDF 应用”会说明如何让“文件”中点开的 PDF 用 Folio 打开。

隐私
• Folio 不收集任何信息，也不连接网络。文件留在你存放的地方：设备上、iCloud 云盘或“文件”里的其他位置。

Folio 会跟随设备语言，支持简体中文、英文和法文。在 iPad 上也可以使用键盘：⌘F 查找，⌘Z 撤销，⌘P 打印。

Folio 免费且开源，另有 Mac 版。

## App Store Connect's questions

- **App Privacy:** Data Not Collected.
- **Encryption:** none beyond Apple's own. `ITSAppUsesNonExemptEncryption` is `NO` in `iOS/Info.plist`, so builds don't ask.
- **Age rating:** None for every question, which gives 4+.
- **Content rights:** no third-party content.
- **Availability:** every country or region except China mainland (which needs an ICP filing), Russia and Belarus. The 27 EU countries also need the account's Digital Services Act trader status, set by the Account Holder or an Admin under Business › Agreements › Compliance › Digital Services Act › Complete Compliance Requirements. Without it, App Store Connect marks them TRADER_STATUS_NOT_PROVIDED and Folio isn't sold there.
- **iPhone and iPad apps on Apple Silicon Macs:** off, since the Mac has its own Folio.
- **App Review notes:** No sign-in. On the launch screen, tap Scan Document to scan paper into a PDF, or Create from Photos for a PDF of some photos; the Create Document tile among the files makes a blank PDF. Or open any PDF from Files.
