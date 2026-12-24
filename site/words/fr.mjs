export default {
  name: 'Français', support: 'Aide', code: 'Code source', privacy: 'Confidentialité', languages: 'Langues', licence: 'Licence MIT', missing: 'Il n’y a pas de page ici', back: 'La page d’accueil de Folio',
  mac: 'Télécharger pour Mac', ios: 'Pour iPhone et iPad',
  needsMac: 'macOS 26 ou ultérieur, sur un Mac à puce Apple. ', needsIos: 'iOS ou iPadOS 26 ou ultérieur. ',
  stores: 'L’App Store ne propose pas encore Folio dans l’Union européenne ni en Chine continentale.',

  home: {
    title: 'Folio : un éditeur de PDF gratuit pour Mac, iPhone et iPad',
    says: 'Remplissez, signez, tamponnez, annotez, numérisez et caviardez vos PDF sur Mac, iPhone et iPad. Ce que vous écrivez prend la police de la page. Gratuit, open source, sans compte ni publicité.',
    h1: 'Écrivez|sur un PDF,|dans sa propre police.',
    lead: 'Folio est un éditeur de PDF gratuit pour Mac, iPhone et iPad. Remplissez, signez, tamponnez, annotez, numérisez et caviardez, sans compte, sans publicité, et sans que rien ne soit envoyé.',
    hint: 'Cliquez ou touchez à côté d’une ligne, puis écrivez', show: 'Voir les ajouts de Folio',
    sheet: {
      about: 'Une page d’exemple, remplie avec Folio', title: 'Jardin partagé de la rue du Port', sub: 'Convention de parcelle, saison 2027', ref: 'Réf. RP-2027-014',
      intro: 'Le comité du jardin prête au jardinier nommé ci-dessous un carré surélevé, du 1er mars au 30 novembre 2027.',
      fields: [['Jardinier :', 'Camille Roche'], ['Carré :', '14, près du portail sud'], ['Téléphone :', '']], here: 'Écrivez ici',
      rules: ['1. Garder le carré planté et désherbé, et le libérer avant le 30 novembre.', '2. Arroser d’abord avec l’eau de pluie. Le robinet sert par temps sec.', '3. Le compost va dans les trois bacs près du portail, rien de cuit.'],
      sums: [['Carré, 1,2 × 2,4 m', '45,00 €'], ['Compost et eau', '12,00 €'], ['Clé de la remise, rendue au départ', '10,00 €']], total: ['À payer avant le 1er mars', 'Payé le 24 décembre', '67,00 €'],
      signed: ['Signature :', 'La signature de Camille Roche'], date: ['Date :', '24/12/2026'], stamp: 'Le tampon bleu et rond du jardin',
    },
    window: ['Ouvre vos PDF là où ils sont', 'Folio travaille sur le fichier dans le dossier où vous le gardez, sur votre appareil ou dans iCloud Drive, et l’enregistre au même endroit. Rien à importer, rien à téléverser. Il repose sur le moteur PDF d’Apple, celui d’Aperçu, avec les commandes d’Apple.', 'Folio avec une convention de parcelle ouverte, remplie, signée et tamponnée'],
    sign: ['Signez une fois, puis touchez', 'Dessinez votre signature, saisissez-la ou récupérez-la sur une photo. Folio la garde sur votre appareil et la pose là où vous touchez. Dessinée ou saisie, elle reste nette à toutes les tailles. Ajouter à toutes les pages met vos initiales sur tout un contrat d’un coup.', 'Le bloc de signature de Folio sur iPhone, avec un nom saisi en écriture cursive'],
    stamp: ['Le tampon de l’entreprise aussi', 'Photographiez un tampon sur du papier blanc. Folio détache l’encre du papier, garde sa couleur et la pose comme le vrai.'],
    scan: ['Du papier au PDF, texte compris', 'Tenez votre iPhone ou iPad au-dessus d’une page. Folio en trouve les bords, prend la photo dès que vous ne bougez plus, redresse la page à sa vraie forme et efface les ombres. Il lit aussi les mots, que vous pouvez rechercher, sélectionner et copier. Sur le Mac, votre iPhone numérise directement dans le fichier.'],
    redact: ['Caviardé, donc disparu', 'Encadrez ce qui doit disparaître, puis choisissez Appliquer les caviardages. Folio refait la page avec du noir à la place, et les mots qui étaient dessous quittent le fichier.', ['La caution de ', ' a été payée par ', ' le 24 décembre.'], 'Sélectionnez cette ligne et copiez-la : ici non plus, il n’y a rien sous le noir.', 'caviardé'],
    pages: ['Chaque page à sa place', 'Organiser les pages montre le fichier en grille. Faites glisser les pages dans l’ordre voulu, tournez-les, sortez-en certaines dans un fichier à part, ou ajoutez-en depuis d’autres PDF, des images et des numérisations.', 'Organiser les pages de Folio sur iPad : une grille de douze pages'],
    jobs: [['Réunir des fichiers, sur le Mac', 'Plusieurs PDF et images n’en font plus qu’un, avec un signet pour chacun.'], ['Scinder', 'Un long fichier en devient plusieurs, numérotés dans l’ordre.'], ['Réduire la taille du fichier', 'Une numérisation lourde devient assez légère pour être envoyée en données mobiles.']],
    read: ['Plus doux pour les yeux, le soir', 'Pages sombres rend le papier sombre et les mots clairs. Rechercher liste chaque résultat avec les mots qui l’entourent. Ajoutez vos propres signets, et chaque fichier se rouvre à la page où vous l’avez laissé.', 'Folio sur le Mac, le soir : une page sombre, et à côté la liste des résultats de la recherche'],
    offline: ['Folio ne se connecte jamais', 'Aucune connexion au réseau : pas de compte, pas de publicité, pas de suivi. Vos fichiers, votre signature et les mots lus dans vos numérisations restent sur votre appareil. Le code est public, chacun peut le vérifier.', 'Lire le code'],
    get: ['Obtenir Folio', 'Gratuit, sans aucun achat intégré.', 'Ouvrez Folio.dmg et faites glisser Folio dans Applications. Apple l’a vérifié : il s’ouvre comme toute autre app.'],
  },

  news: {
    title: 'Nouveautés de la version 1.2',
    all: ['Arrive d’abord sur iPhone et iPad, puis sur le Mac', ['Tirez une annotation par son coin pour l’agrandir, et changez sa couleur ou son épaisseur quand vous voulez.', 'Les zones de texte prennent plusieurs lignes, et les traits du stylo sont lisses.', 'Chaque outil retient sa couleur et son épaisseur.', 'Vos propres signets, la liste de tous les résultats d’une recherche, et Pages sombres.', 'Aplatir les annotations les intègre à la page, avec les champs remplis.', 'Réduire la taille du fichier rend une numérisation assez légère pour être envoyée.']],
    mac: ['Bientôt aussi sur le Mac', ['Réunir des fichiers fait un seul PDF de plusieurs.', 'Tampons, dates, signatures tirées d’une photo, et initiales sur toutes les pages d’un coup.', 'Organiser les pages, scinder, mots de passe et caviardage.', 'Reconnaître le texte permet de chercher dans une numérisation, et votre iPhone numérise directement dans un fichier.', 'Le français et le chinois.']],
  },

  update: {
    title: 'Mises à jour de Folio', says: 'La dernière version de Folio et ses nouveautés.',
    latest: 'La dernière version est Folio {new}', same: 'Vous avez la dernière version, Folio {new}', old: 'Folio {new} est sorti. Vous avez la version {yours}.',
    how: 'Sur le Mac, téléchargez Folio, ouvrez-le et faites-le glisser dans Applications à la place de l’ancien. Votre signature et vos réglages restent. Sur iPhone et iPad, l’App Store s’en charge.',
  },

  help: {
    title: 'Aide de Folio', says: 'Des réponses pour ouvrir, annoter, signer et enregistrer vos PDF avec Folio sur Mac, iPhone et iPad.',
    lead: 'Les questions les plus fréquentes. Si la vôtre n’y est pas, <a href="https://github.com/Josephhamze/folio/issues">posez-la sur GitHub</a>.',
    groups: [
      ['Ouvrir des fichiers', [
        ['Comment ouvrir tous mes PDF dans Folio ?', 'Sur le Mac, la fenêtre d’accueil de Folio le propose. Ou sélectionnez un PDF dans le Finder, choisissez Fichier › Lire les informations, choisissez Folio sous Ouvrir avec, puis cliquez sur Tout modifier.', 'Sur iPhone et iPad, maintenez le doigt sur un PDF dans Fichiers, choisissez Lire les informations, puis Folio à côté de Toujours ouvrir avec, et appliquez-le à tous les documents PDF.'],
        ['Mon Mac dit qu’Apple n’a pas pu vérifier un PDF', 'C’est macOS qui se méfie d’un PDF téléchargé et réglé pour s’ouvrir dans une autre app que votre app habituelle. Le fichier et Folio n’ont rien. Faites un clic droit sur le PDF et choisissez Ouvrir avec › Folio, ou faites de Folio votre app PDF par défaut.'],
        ['Comment fonctionnent les mots de passe ?', 'Folio demande le mot de passe d’un fichier dans la fenêtre. Outils › Mot de passe en met un, le change ou l’enlève, une fois le fichier enregistré. Personne ne peut retrouver un mot de passe perdu, Folio non plus.'],
      ]],
      ['Annotations et texte', [
        ['Comment déplacer, agrandir ou supprimer une annotation ?', 'Choisissez l’outil Sélectionner, puis l’annotation. Faites-la glisser pour la déplacer, tirez un coin pour l’agrandir, et utilisez le bouton de couleur pour sa couleur et son épaisseur. La corbeille, ou la touche Supprimer, l’enlève. Tout peut être annulé.'],
        ['Comment changer la police ou la taille de ce que j’ai écrit ?', 'Folio les prend du texte le plus proche sur la page. Tirez un coin de la zone de texte pour agrandir ou réduire les mots. Sur le Mac, ⌘T ouvre les polices.'],
        ['Puis-je changer des mots déjà dans le PDF ?', 'Oui, avec Modifier le texte : Folio couvre la ligne et écrit la vôtre par-dessus. Les anciens mots restent dans le fichier, dessous. Pour les enlever pour de bon, utilisez Caviarder, puis Appliquer les caviardages.'],
        ['D’autres peuvent-ils déplacer ou supprimer mes annotations ?', 'Oui, dans la plupart des apps PDF. Outils › Aplatir les annotations les intègre à la page avec les champs remplis, et personne ne le peut plus. Les notes restent telles quelles. Gardez d’abord une copie si vous pensez les modifier plus tard.'],
      ]],
      ['Enregistrer, envoyer, numériser', [
        ['Quand mon fichier est-il enregistré ?', 'Sur iPhone et iPad, au fur et à mesure. Sur le Mac, quand vous appuyez sur ⌘S ; si vous fermez un fichier modifié, Folio vous demande d’abord s’il faut l’enregistrer.'],
        ['Le fichier est trop lourd à envoyer', 'Outils › Réduire la taille du fichier allège les images d’une numérisation et affiche la taille avant et après. Enregistrez d’abord une copie si vous avez aussi besoin de la pleine qualité.'],
        ['Puis-je chercher dans une numérisation ?', 'Outils › Reconnaître le texte lit les pages sur votre appareil, en français, en anglais, en chinois et dans bien d’autres langues. Rechercher trouve ensuite les mots, et vous pouvez les sélectionner et les copier.'],
      ]],
      ['L’app', [
        ['Comment mettre Folio à jour ?', 'Sur le Mac, choisissez Folio › Rechercher des mises à jour. Une page de ce site s’ouvre et dit si vous avez la dernière version. Jusqu’à la 1.1, cette commande n’existe pas : téléchargez de nouveau Folio sur ce site et remplacez l’ancienne copie. Sur iPhone et iPad, l’App Store s’en charge.'],
        ['Comment changer sa langue ?', 'Folio suit votre appareil : français, anglais ou chinois simplifié. Pour ne changer que Folio, sur le Mac, Réglages Système › Général › Langue et région › Applications ; sur iPhone et iPad, Réglages › Apps › Folio › Langue.'],
        ['Pourquoi Folio n’est-il pas dans mon App Store ?', 'Folio n’est pas encore sur l’App Store dans l’Union européenne, en Chine continentale, en Russie ni en Biélorussie. La version Mac se télécharge sur ce site dans tous les pays.'],
      ]],
    ],
    keys: ['Raccourcis', [['V', 'Sélectionner'], ['H', 'Surligner'], ['T', 'Zone de texte'], ['S', 'Signer'], ['C', 'Tampon'], ['D', 'Date'], ['X', 'Caviarder'], ['⌘F', 'Rechercher'], ['⌘D', 'Ajouter un signet'], ['⌥⌘O', 'Organiser les pages'], ['⌘[ ⌘]', 'Précédent et Suivant'], ['⌘T', 'Polices']], 'Sur le Mac. Les raccourcis avec ⌘ marchent aussi sur un iPad avec clavier, sauf ⌘T.'],
  },

  policy: {
    title: 'Confidentialité', says: 'Folio ne recueille rien sur vous, ni sur le Mac, ni sur l’iPhone, ni sur l’iPad.', date: 'Dernière mise à jour le 24 décembre 2026.',
    parts: [
      ['Vos fichiers restent où vous les gardez', 'Folio ouvre et enregistre les PDF sur place, dans les dossiers, dans iCloud Drive ou aux autres emplacements que vous choisissez, et ne les envoie nulle part. Un fichier ne quitte votre appareil que lorsque vous le partagez, et seulement vers la destination que vous choisissez.'],
      ['Vos signatures restent sur votre appareil', 'Votre signature, vos initiales et votre tampon, ainsi que la page où vous avez laissé chaque fichier, sont gardés dans les réglages de Folio sur votre appareil. Quand vous créez une signature ou un tampon à partir d’une image, Folio ne voit que l’image choisie, et ne garde que l’encre qu’il en détache.'],
      ['L’appareil photo ne sert qu’à numériser', 'Sur iPhone et iPad, Folio n’utilise l’appareil photo que pendant que vous numérisez, et ne garde que les pages numérisées, dans le document où vous les mettez.'],
      ['La reconnaissance du texte se fait sur votre appareil', 'Reconnaître le texte lit vos pages avec la reconnaissance du système, sur votre appareil. Rien n’est envoyé pour être lu.'],
      ['Pas de réseau', 'Folio n’établit lui-même aucune connexion : pas de compte, pas de statistiques, pas de publicité, pas de suivi. Sur le Mac, Rechercher des mises à jour et Aide de Folio ouvrent une page de ce site dans votre navigateur. L’adresse de la première porte le numéro de version de Folio, et rien d’autre.'],
      ['Ce site', 'Il ne dépose aucun cookie et ne tient aucune statistique. Cloudflare, qui le distribue, voit l’adresse réseau de qui demande une page, comme tout hébergeur.'],
    ],
    ask: 'Pour toute question, voyez <a href="https://github.com/Josephhamze/folio/issues">les tickets de Folio sur GitHub</a>.',
  },
}
