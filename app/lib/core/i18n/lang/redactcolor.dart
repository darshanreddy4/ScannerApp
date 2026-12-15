/// Text of the colour choice in Hide text in a PDF.
library;

const Map<String, String> hiRedactColor = {
  'Match the page': 'पेज जैसा रंग',
  'Choose a colour': 'रंग चुनें',
  'Colour code': 'रंग कोड',
  'That is not a colour code.': 'यह रंग कोड नहीं है।',
  'Paste': 'चिपकाएँ',
  'Use this colour': 'यह रंग इस्तेमाल करें',
  'Tap the page where the colour is.': 'पेज पर उस जगह टैप करें जहाँ वह रंग है।',
  'Remove this box?': 'यह बॉक्स हटाएँ?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'जो छिपाना है उस पर पेज पर उँगली खींचें। किसी बॉक्स को हटाने के लिए उस पर टैप करें।',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'नाम, नंबर या कोई भी निजी चीज़ पर खींचें। नई PDF बनने से पहले ये हिस्से रंग दिए जाते हैं, इसलिए उनके नीचे का टेक्स्ट फ़ाइल में बिल्कुल नहीं रहता और कॉपी नहीं किया जा सकता। डिफ़ॉल्ट रंग काला है; आप कोई भी रंग चुन सकते हैं या पेज से रंग कॉपी कर सकते हैं। पेज तस्वीर बन जाते हैं, इसलिए उन पर टेक्स्ट चुना नहीं जा सकता। आपकी मूल फ़ाइल नहीं बदलती।',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'छिपाए गए हिस्से फ़ाइल में ढके हैं और उनके नीचे का सब कुछ हट चुका है। मूल फ़ाइल नहीं, यह कॉपी साझा करें।',
};

const Map<String, String> esRedactColor = {
  'Match the page': 'Igualar la página',
  'Choose a colour': 'Elegir un color',
  'Colour code': 'Código de color',
  'That is not a colour code.': 'Eso no es un código de color.',
  'Paste': 'Pegar',
  'Use this colour': 'Usar este color',
  'Tap the page where the colour is.': 'Toca la página donde está el color.',
  'Remove this box?': '¿Quitar este recuadro?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Arrastra sobre la página lo que quieras ocultar. Toca un recuadro para quitarlo.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Dibuja sobre nombres, números o cualquier dato privado. Las zonas se pintan antes de crear el nuevo PDF, así que el texto que hay debajo no está en el archivo y no se puede copiar. El negro es el color por defecto; puedes elegir cualquier color o copiar uno de la página. Las páginas pasan a ser imágenes, por lo que no se puede seleccionar su texto. Tu archivo original no cambia.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Las zonas ocultas están cubiertas en el archivo y lo que había debajo ya no existe. Comparte esta copia, no el original.',
};

const Map<String, String> frRedactColor = {
  'Match the page': 'Couleur de la page',
  'Choose a colour': 'Choisir une couleur',
  'Colour code': 'Code couleur',
  'That is not a colour code.': 'Ce n’est pas un code couleur.',
  'Paste': 'Coller',
  'Use this colour': 'Utiliser cette couleur',
  'Tap the page where the colour is.': 'Touchez la page à l’endroit de la couleur.',
  'Remove this box?': 'Supprimer ce cadre ?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Glissez sur la page par-dessus ce qu’il faut cacher. Touchez un cadre pour le supprimer.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Dessinez sur les noms, les numéros ou toute information privée. Les zones sont peintes avant la création du nouveau PDF : le texte en dessous n’est plus du tout dans le fichier et ne peut pas être copié. Le noir est la couleur par défaut ; vous pouvez choisir n’importe quelle couleur ou en copier une depuis la page. Les pages deviennent des images, donc leur texte ne peut pas être sélectionné. Votre fichier d’origine n’est pas modifié.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Les zones cachées sont recouvertes dans le fichier et ce qu’il y avait dessous a disparu. Partagez cette copie, pas l’original.',
};

const Map<String, String> deRedactColor = {
  'Match the page': 'Farbe der Seite',
  'Choose a colour': 'Farbe wählen',
  'Colour code': 'Farbcode',
  'That is not a colour code.': 'Das ist kein Farbcode.',
  'Paste': 'Einfügen',
  'Use this colour': 'Diese Farbe verwenden',
  'Tap the page where the colour is.': 'Tippe auf die Stelle der Seite mit der Farbe.',
  'Remove this box?': 'Dieses Feld entfernen?',
  'Drag on a page over what to hide. Tap a box to remove it.':
      'Ziehe auf der Seite über das, was verborgen werden soll. Tippe auf ein Feld, um es zu entfernen.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Ziehe über Namen, Nummern oder alles Private. Die Bereiche werden übermalt, bevor die neue PDF entsteht, daher ist der Text darunter gar nicht in der Datei und lässt sich nicht herauskopieren. Standard ist Schwarz; du kannst jede Farbe wählen oder eine von der Seite übernehmen. Die Seiten werden zu Bildern, daher lässt sich darauf kein Text markieren. Deine Originaldatei bleibt unverändert.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Die verborgenen Bereiche sind in der Datei überdeckt, und was darunter war, ist weg. Teile diese Kopie, nicht das Original.',
};

const Map<String, String> ptRedactColor = {
  'Match the page': 'Cor da página',
  'Choose a colour': 'Escolher uma cor',
  'Colour code': 'Código da cor',
  'That is not a colour code.': 'Isso não é um código de cor.',
  'Paste': 'Colar',
  'Use this colour': 'Usar esta cor',
  'Tap the page where the colour is.': 'Toque na página onde está a cor.',
  'Remove this box?': 'Remover esta caixa?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Arraste na página sobre o que quer esconder. Toque numa caixa para removê-la.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Desenhe sobre nomes, números ou qualquer dado privado. As áreas são pintadas antes de o novo PDF ser criado, então o texto por baixo não está no arquivo e não pode ser copiado. O preto é a cor padrão; você pode escolher qualquer cor ou copiar uma da página. As páginas viram imagens, por isso o texto nelas não pode ser selecionado. O arquivo original não é alterado.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'As áreas escondidas ficam cobertas no arquivo e o que havia por baixo desapareceu. Compartilhe esta cópia, não o original.',
};

const Map<String, String> arRedactColor = {
  'Match the page': 'لون الصفحة',
  'Choose a colour': 'اختر لونًا',
  'Colour code': 'رمز اللون',
  'That is not a colour code.': 'هذا ليس رمز لون.',
  'Paste': 'لصق',
  'Use this colour': 'استخدم هذا اللون',
  'Tap the page where the colour is.': 'المس الصفحة حيث يوجد اللون.',
  'Remove this box?': 'إزالة هذا المربع؟',
  'Drag on a page over what to hide. Tap a box to remove it.': 'اسحب على الصفحة فوق ما تريد إخفاءه. المس مربعًا لإزالته.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'ارسم فوق الأسماء أو الأرقام أو أي شيء خاص. تُلوَّن المناطق قبل إنشاء ملف PDF الجديد، لذا لا يوجد النص الذي تحتها في الملف إطلاقًا ولا يمكن نسخه. الأسود هو الافتراضي؛ يمكنك اختيار أي لون أو نسخ لون من الصفحة. تتحول الصفحات إلى صور، فلا يمكن تحديد النص عليها. ملفك الأصلي لا يتغير.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'المناطق المخفية مغطاة في الملف وما كان تحتها اختفى. شارك هذه النسخة وليس الأصل.',
};

const Map<String, String> urRedactColor = {
  'Match the page': 'صفحے جیسا رنگ',
  'Choose a colour': 'رنگ چنیں',
  'Colour code': 'رنگ کوڈ',
  'That is not a colour code.': 'یہ رنگ کا کوڈ نہیں ہے۔',
  'Paste': 'چسپاں کریں',
  'Use this colour': 'یہ رنگ استعمال کریں',
  'Tap the page where the colour is.': 'صفحے پر اس جگہ ٹیپ کریں جہاں وہ رنگ ہے۔',
  'Remove this box?': 'یہ باکس ہٹائیں؟',
  'Drag on a page over what to hide. Tap a box to remove it.': 'جو چھپانا ہے اس پر صفحے پر انگلی پھیریں۔ باکس ہٹانے کے لیے اس پر ٹیپ کریں۔',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'ناموں، نمبروں یا کسی بھی نجی چیز پر پھیریں۔ نئی PDF بننے سے پہلے یہ حصے رنگ دیے جاتے ہیں، اس لیے ان کے نیچے کا متن فائل میں بالکل نہیں رہتا اور کاپی نہیں ہو سکتا۔ طے شدہ رنگ کالا ہے؛ آپ کوئی بھی رنگ چن سکتے ہیں یا صفحے سے رنگ کاپی کر سکتے ہیں۔ صفحات تصویر بن جاتے ہیں، اس لیے ان پر متن منتخب نہیں ہو سکتا۔ آپ کی اصل فائل نہیں بدلتی۔',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'چھپائے گئے حصے فائل میں ڈھکے ہوئے ہیں اور ان کے نیچے جو کچھ تھا وہ ختم ہو چکا ہے۔ اصل نہیں، یہ کاپی شیئر کریں۔',
};

const Map<String, String> zhRedactColor = {
  'Match the page': '取页面颜色',
  'Choose a colour': '选择颜色',
  'Colour code': '颜色代码',
  'That is not a colour code.': '这不是有效的颜色代码。',
  'Paste': '粘贴',
  'Use this colour': '使用此颜色',
  'Tap the page where the colour is.': '点按页面上要取色的位置。',
  'Remove this box?': '删除此方框？',
  'Drag on a page over what to hide. Tap a box to remove it.': '在页面上拖过要隐藏的内容。点按方框可将其删除。',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      '在姓名、号码或任何隐私内容上拖动。生成新 PDF 之前这些区域会被涂上颜色，所以下面的文字根本不在文件里，也无法被复制。默认是黑色；你可以选择任意颜色，或从页面上取色。页面会变成图片，因此其中的文字无法选中。原文件不会改变。',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.': '隐藏的区域在文件中已被覆盖，下面的内容已不复存在。请分享这份副本，而不是原件。',
};

const Map<String, String> jaRedactColor = {
  'Match the page': 'ページの色を取る',
  'Choose a colour': '色を選ぶ',
  'Colour code': 'カラーコード',
  'That is not a colour code.': 'カラーコードではありません。',
  'Paste': '貼り付け',
  'Use this colour': 'この色を使う',
  'Tap the page where the colour is.': '色を取りたい場所をページ上でタップしてください。',
  'Remove this box?': 'この枠を削除しますか？',
  'Drag on a page over what to hide. Tap a box to remove it.': '隠したい部分をページ上でなぞります。枠をタップすると削除できます。',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      '名前や番号など、見せたくない部分をなぞります。新しい PDF を作る前にその部分が塗りつぶされるため、下の文字はファイルに残らず、コピーもできません。初期の色は黒ですが、好きな色を選ぶか、ページから色を取ることもできます。ページは画像になるので、文字は選択できません。元のファイルは変更されません。',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      '隠した部分はファイル内で覆われ、下にあったものは消えています。元のファイルではなく、このコピーを共有してください。',
};

const Map<String, String> knRedactColor = {
  'Match the page': 'ಪುಟದ ಬಣ್ಣ ತೆಗೆಯಿರಿ',
  'Choose a colour': 'ಬಣ್ಣ ಆರಿಸಿ',
  'Colour code': 'ಬಣ್ಣದ ಕೋಡ್',
  'That is not a colour code.': 'ಇದು ಬಣ್ಣದ ಕೋಡ್ ಅಲ್ಲ.',
  'Paste': 'ಅಂಟಿಸಿ',
  'Use this colour': 'ಈ ಬಣ್ಣ ಬಳಸಿ',
  'Tap the page where the colour is.': 'ಬಣ್ಣ ಇರುವ ಜಾಗದಲ್ಲಿ ಪುಟವನ್ನು ಟ್ಯಾಪ್ ಮಾಡಿ.',
  'Remove this box?': 'ಈ ಪೆಟ್ಟಿಗೆಯನ್ನು ತೆಗೆಯಬೇಕೆ?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'ಮರೆಮಾಡಬೇಕಾದ ಭಾಗದ ಮೇಲೆ ಪುಟದಲ್ಲಿ ಎಳೆಯಿರಿ. ಪೆಟ್ಟಿಗೆಯನ್ನು ತೆಗೆಯಲು ಅದನ್ನು ಟ್ಯಾಪ್ ಮಾಡಿ.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'ಹೆಸರು, ಸಂಖ್ಯೆ ಅಥವಾ ಯಾವುದೇ ಖಾಸಗಿ ಮಾಹಿತಿಯ ಮೇಲೆ ಎಳೆಯಿರಿ. ಹೊಸ PDF ಮಾಡುವ ಮೊದಲು ಆ ಭಾಗಗಳಿಗೆ ಬಣ್ಣ ಹಚ್ಚಲಾಗುತ್ತದೆ, ಆದ್ದರಿಂದ ಅವುಗಳ ಕೆಳಗಿನ ಪಠ್ಯ ಫೈಲ್‌ನಲ್ಲಿ ಇರುವುದೇ ಇಲ್ಲ ಮತ್ತು ನಕಲಿಸಲು ಸಾಧ್ಯವಿಲ್ಲ. ಕಪ್ಪು ಡೀಫಾಲ್ಟ್; ನೀವು ಯಾವುದೇ ಬಣ್ಣ ಆರಿಸಬಹುದು ಅಥವಾ ಪುಟದಿಂದ ಬಣ್ಣ ನಕಲಿಸಬಹುದು. ಪುಟಗಳು ಚಿತ್ರಗಳಾಗುತ್ತವೆ, ಆದ್ದರಿಂದ ಅವುಗಳ ಮೇಲಿನ ಪಠ್ಯ ಆಯ್ಕೆ ಮಾಡಲಾಗುವುದಿಲ್ಲ. ನಿಮ್ಮ ಮೂಲ ಫೈಲ್ ಬದಲಾಗುವುದಿಲ್ಲ.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'ಮರೆಮಾಡಿದ ಭಾಗಗಳು ಫೈಲ್‌ನಲ್ಲಿ ಮುಚ್ಚಲ್ಪಟ್ಟಿವೆ, ಅವುಗಳ ಕೆಳಗಿದ್ದದ್ದು ಹೋಗಿದೆ. ಮೂಲವನ್ನಲ್ಲ, ಈ ಪ್ರತಿಯನ್ನು ಹಂಚಿಕೊಳ್ಳಿ.',
};

const Map<String, String> mrRedactColor = {
  'Match the page': 'पानाचा रंग घ्या',
  'Choose a colour': 'रंग निवडा',
  'Colour code': 'रंग कोड',
  'That is not a colour code.': 'हा रंग कोड नाही.',
  'Paste': 'चिकटवा',
  'Use this colour': 'हा रंग वापरा',
  'Tap the page where the colour is.': 'ज्या जागी रंग आहे तिथे पानावर टॅप करा.',
  'Remove this box?': 'हा बॉक्स काढायचा?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'लपवायचे आहे त्यावर पानावर बोट फिरवा. बॉक्स काढण्यासाठी त्यावर टॅप करा.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'नावे, क्रमांक किंवा कोणत्याही खासगी गोष्टीवर बोट फिरवा. नवीन PDF तयार होण्यापूर्वी ते भाग रंगवले जातात, त्यामुळे त्यांखालील मजकूर फाइलमध्ये अजिबात राहत नाही आणि कॉपी करता येत नाही. डीफॉल्ट रंग काळा आहे; तुम्ही कोणताही रंग निवडू शकता किंवा पानावरून रंग कॉपी करू शकता. पाने चित्र बनतात, त्यामुळे त्यावरील मजकूर निवडता येत नाही. तुमची मूळ फाइल बदलत नाही.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'लपवलेले भाग फाइलमध्ये झाकलेले आहेत आणि त्यांखाली जे होते ते गेले आहे. मूळ नव्हे, ही प्रत शेअर करा.',
};

const Map<String, String> taRedactColor = {
  'Match the page': 'பக்கத்தின் நிறம்',
  'Choose a colour': 'நிறத்தைத் தேர்வு செய்',
  'Colour code': 'நிறக் குறியீடு',
  'That is not a colour code.': 'இது நிறக் குறியீடு அல்ல.',
  'Paste': 'ஒட்டு',
  'Use this colour': 'இந்த நிறத்தைப் பயன்படுத்து',
  'Tap the page where the colour is.': 'நிறம் உள்ள இடத்தில் பக்கத்தைத் தட்டவும்.',
  'Remove this box?': 'இந்தப் பெட்டியை நீக்கவா?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'மறைக்க வேண்டியதன் மேல் பக்கத்தில் இழுக்கவும். பெட்டியை நீக்க அதைத் தட்டவும்.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'பெயர்கள், எண்கள் அல்லது தனிப்பட்ட எதன் மேலும் இழுக்கவும். புதிய PDF உருவாகும் முன் அந்தப் பகுதிகளுக்கு நிறம் பூசப்படுகிறது, அதனால் அவற்றின் கீழுள்ள உரை கோப்பிலேயே இருக்காது, நகலெடுக்கவும் முடியாது. இயல்புநிலை கருப்பு; எந்த நிறத்தையும் தேர்வு செய்யலாம் அல்லது பக்கத்திலிருந்து நிறத்தை நகலெடுக்கலாம். பக்கங்கள் படங்களாகின்றன, அதனால் அவற்றில் உரையைத் தேர்ந்தெடுக்க முடியாது. உங்கள் அசல் கோப்பு மாறாது.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'மறைக்கப்பட்ட பகுதிகள் கோப்பில் மூடப்பட்டுள்ளன, அவற்றின் கீழ் இருந்தது போய்விட்டது. அசலை அல்ல, இந்த நகலைப் பகிரவும்.',
};

const Map<String, String> teRedactColor = {
  'Match the page': 'పేజీ రంగు తీసుకో',
  'Choose a colour': 'రంగును ఎంచుకోండి',
  'Colour code': 'రంగు కోడ్',
  'That is not a colour code.': 'ఇది రంగు కోడ్ కాదు.',
  'Paste': 'అతికించు',
  'Use this colour': 'ఈ రంగును వాడండి',
  'Tap the page where the colour is.': 'రంగు ఉన్న చోట పేజీపై తట్టండి.',
  'Remove this box?': 'ఈ పెట్టెను తీసివేయాలా?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'దాచాల్సిన దానిపై పేజీలో లాగండి. పెట్టెను తీసివేయడానికి దానిపై తట్టండి.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'పేర్లు, నంబర్లు లేదా ఏదైనా ప్రైవేట్ సమాచారంపై లాగండి. కొత్త PDF తయారయ్యే ముందు ఆ భాగాలకు రంగు వేస్తారు, కాబట్టి వాటి కింది టెక్స్ట్ ఫైల్‌లో అసలు ఉండదు, కాపీ చేయలేరు. డిఫాల్ట్ నలుపు; మీరు ఏ రంగునైనా ఎంచుకోవచ్చు లేదా పేజీ నుండి రంగును కాపీ చేయవచ్చు. పేజీలు చిత్రాలవుతాయి, కాబట్టి వాటిపై టెక్స్ట్‌ను ఎంచుకోలేరు. మీ అసలు ఫైల్ మారదు.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'దాచిన భాగాలు ఫైల్‌లో కప్పబడ్డాయి, వాటి కింద ఉన్నది పోయింది. అసలుది కాదు, ఈ కాపీని షేర్ చేయండి.',
};

const Map<String, String> mlRedactColor = {
  'Match the page': 'പേജിന്റെ നിറം എടുക്കുക',
  'Choose a colour': 'നിറം തിരഞ്ഞെടുക്കുക',
  'Colour code': 'നിറത്തിന്റെ കോഡ്',
  'That is not a colour code.': 'ഇത് നിറത്തിന്റെ കോഡല്ല.',
  'Paste': 'ഒട്ടിക്കുക',
  'Use this colour': 'ഈ നിറം ഉപയോഗിക്കുക',
  'Tap the page where the colour is.': 'നിറമുള്ള സ്ഥലത്ത് പേജിൽ ടാപ്പ് ചെയ്യുക.',
  'Remove this box?': 'ഈ ബോക്സ് നീക്കണോ?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'മറയ്ക്കേണ്ടതിന്റെ മുകളിൽ പേജിൽ വലിക്കുക. ബോക്സ് നീക്കാൻ അതിൽ ടാപ്പ് ചെയ്യുക.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'പേരുകൾ, നമ്പറുകൾ അല്ലെങ്കിൽ സ്വകാര്യമായ എന്തിന്റെയും മുകളിൽ വലിക്കുക. പുതിയ PDF ഉണ്ടാക്കുന്നതിനു മുമ്പ് ആ ഭാഗങ്ങൾക്ക് നിറം പൂശുന്നു, അതിനാൽ അവയ്ക്ക് താഴെയുള്ള ടെക്സ്റ്റ് ഫയലിൽ ഉണ്ടാകില്ല, പകർത്താനും കഴിയില്ല. കറുപ്പാണ് ഡിഫോൾട്ട്; ഏത് നിറവും തിരഞ്ഞെടുക്കാം, അല്ലെങ്കിൽ പേജിൽ നിന്ന് നിറം പകർത്താം. പേജുകൾ ചിത്രങ്ങളാകുന്നു, അതിനാൽ അവയിലെ ടെക്സ്റ്റ് തിരഞ്ഞെടുക്കാൻ കഴിയില്ല. നിങ്ങളുടെ യഥാർത്ഥ ഫയൽ മാറില്ല.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'മറച്ച ഭാഗങ്ങൾ ഫയലിൽ മൂടിയിരിക്കുന്നു, അവയ്ക്ക് താഴെ ഉണ്ടായിരുന്നത് പോയി. യഥാർത്ഥ ഫയലല്ല, ഈ പകർപ്പ് പങ്കിടുക.',
};

const Map<String, String> itRedactColor = {
  'Match the page': 'Colore della pagina',
  'Choose a colour': 'Scegli un colore',
  'Colour code': 'Codice colore',
  'That is not a colour code.': 'Non è un codice colore.',
  'Paste': 'Incolla',
  'Use this colour': 'Usa questo colore',
  'Tap the page where the colour is.': 'Tocca la pagina dove si trova il colore.',
  'Remove this box?': 'Rimuovere questo riquadro?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Trascina sulla pagina su ciò che vuoi nascondere. Tocca un riquadro per rimuoverlo.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Disegna su nomi, numeri o qualsiasi dato privato. Le aree vengono coperte prima di creare il nuovo PDF, quindi il testo sotto non è affatto nel file e non può essere copiato. Il nero è il colore predefinito; puoi scegliere qualsiasi colore o copiarne uno dalla pagina. Le pagine diventano immagini, quindi il loro testo non può essere selezionato. Il file originale non cambia.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Le aree nascoste sono coperte nel file e ciò che c’era sotto non esiste più. Condividi questa copia, non l’originale.',
};

const Map<String, String> nlRedactColor = {
  'Match the page': 'Kleur van de pagina',
  'Choose a colour': 'Kies een kleur',
  'Colour code': 'Kleurcode',
  'That is not a colour code.': 'Dat is geen kleurcode.',
  'Paste': 'Plakken',
  'Use this colour': 'Deze kleur gebruiken',
  'Tap the page where the colour is.': 'Tik op de pagina waar de kleur zit.',
  'Remove this box?': 'Dit vak verwijderen?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Sleep op de pagina over wat je wilt verbergen. Tik op een vak om het te verwijderen.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Teken over namen, nummers of iets anders privés. De gebieden worden overschilderd voordat de nieuwe pdf wordt gemaakt, dus de tekst eronder staat helemaal niet in het bestand en kan niet worden gekopieerd. Zwart is de standaard; je kunt elke kleur kiezen of er een van de pagina overnemen. De pagina’s worden afbeeldingen, dus tekst erop kan niet worden geselecteerd. Je originele bestand verandert niet.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'De verborgen gebieden zijn in het bestand bedekt en wat eronder stond is weg. Deel deze kopie, niet het origineel.',
};

const Map<String, String> plRedactColor = {
  'Match the page': 'Kolor ze strony',
  'Choose a colour': 'Wybierz kolor',
  'Colour code': 'Kod koloru',
  'That is not a colour code.': 'To nie jest kod koloru.',
  'Paste': 'Wklej',
  'Use this colour': 'Użyj tego koloru',
  'Tap the page where the colour is.': 'Dotknij strony w miejscu, gdzie jest kolor.',
  'Remove this box?': 'Usunąć to pole?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Przeciągnij po stronie po tym, co ukryć. Dotknij pola, aby je usunąć.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Zaznacz imiona, numery lub cokolwiek prywatnego. Obszary są zamalowywane, zanim powstanie nowy PDF, więc tekstu pod spodem w ogóle nie ma w pliku i nie da się go skopiować. Domyślnie jest czarny; możesz wybrać dowolny kolor lub skopiować go ze strony. Strony stają się obrazami, więc nie można na nich zaznaczać tekstu. Twój oryginalny plik się nie zmienia.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Ukryte obszary są w pliku zakryte, a to, co było pod spodem, zniknęło. Udostępnij tę kopię, a nie oryginał.',
};

const Map<String, String> trRedactColor = {
  'Match the page': 'Sayfadan renk al',
  'Choose a colour': 'Renk seç',
  'Colour code': 'Renk kodu',
  'That is not a colour code.': 'Bu bir renk kodu değil.',
  'Paste': 'Yapıştır',
  'Use this colour': 'Bu rengi kullan',
  'Tap the page where the colour is.': 'Sayfada rengin olduğu yere dokun.',
  'Remove this box?': 'Bu kutu kaldırılsın mı?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Gizlemek istediğin yerin üzerinde sayfada sürükle. Bir kutuyu kaldırmak için ona dokun.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'İsimlerin, numaraların veya özel her şeyin üzerinde sürükle. Yeni PDF yapılmadan önce bu alanlar boyanır, bu yüzden altındaki metin dosyada hiç yoktur ve kopyalanamaz. Varsayılan siyahtır; istediğin rengi seçebilir veya sayfadan bir renk kopyalayabilirsin. Sayfalar resme dönüşür, bu yüzden üzerindeki metin seçilemez. Özgün dosyan değişmez.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Gizlenen alanlar dosyada kapatılmıştır ve altında ne varsa gitmiştir. Aslını değil, bu kopyayı paylaş.',
};

const Map<String, String> ruRedactColor = {
  'Match the page': 'Цвет со страницы',
  'Choose a colour': 'Выберите цвет',
  'Colour code': 'Код цвета',
  'That is not a colour code.': 'Это не код цвета.',
  'Paste': 'Вставить',
  'Use this colour': 'Использовать этот цвет',
  'Tap the page where the colour is.': 'Коснитесь страницы там, где нужный цвет.',
  'Remove this box?': 'Удалить эту рамку?',
  'Drag on a page over what to hide. Tap a box to remove it.': 'Проведите по странице поверх того, что нужно скрыть. Коснитесь рамки, чтобы удалить её.',
  'Draw over names, numbers or anything private. The areas are painted over before the new PDF is made, so the text under them is not in the file at all and cannot be copied out. Black is the default; you can pick any colour, or copy one from the page. The pages become pictures, so no text on them can be selected. Your original file is not changed.':
      'Проведите по именам, номерам или любым личным данным. Эти области закрашиваются до создания нового PDF, поэтому текста под ними в файле нет совсем и скопировать его нельзя. По умолчанию цвет чёрный; можно выбрать любой цвет или взять его со страницы. Страницы становятся картинками, поэтому текст на них нельзя выделить. Исходный файл не меняется.',
  'The hidden areas are covered in the file and what was under them is gone. Share this copy, not the original.':
      'Скрытые области в файле закрыты, а то, что было под ними, исчезло. Делитесь этой копией, а не оригиналом.',
};
