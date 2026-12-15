/// Save choices of the Word editor: the Word file or a PDF of it.

const Map<String, String> hiDocSave = {
  'As a Word file': 'Word फ़ाइल के रूप में',
  'As a PDF': 'PDF के रूप में',
  'Share as PDF': 'PDF के रूप में शेयर करें',
  'Save PDF to Files': 'PDF को फ़ाइलों में सहेजें',
  'Save PDF in Doculoom': 'PDF को Doculoom में सहेजें',
  'Anyone can open it and the pages look the same': 'कोई भी इसे खोल सकता है और पेज वैसे ही दिखते हैं',
  'The PDF could not be made.': 'PDF नहीं बन सका।',
};

const Map<String, String> esDocSave = {
  'As a Word file': 'Como archivo de Word',
  'As a PDF': 'Como PDF',
  'Share as PDF': 'Compartir como PDF',
  'Save PDF to Files': 'Guardar el PDF en Archivos',
  'Save PDF in Doculoom': 'Guardar el PDF en Doculoom',
  'Anyone can open it and the pages look the same': 'Cualquiera puede abrirlo y las páginas se ven igual',
  'The PDF could not be made.': 'No se pudo crear el PDF.',
};

const Map<String, String> frDocSave = {
  'As a Word file': 'En fichier Word',
  'As a PDF': 'En PDF',
  'Share as PDF': 'Partager en PDF',
  'Save PDF to Files': 'Enregistrer le PDF dans Fichiers',
  'Save PDF in Doculoom': 'Enregistrer le PDF dans Doculoom',
  'Anyone can open it and the pages look the same': 'Tout le monde peut l’ouvrir et les pages restent identiques',
  'The PDF could not be made.': 'Le PDF n’a pas pu être créé.',
};

const Map<String, String> deDocSave = {
  'As a Word file': 'Als Word-Datei',
  'As a PDF': 'Als PDF',
  'Share as PDF': 'Als PDF teilen',
  'Save PDF to Files': 'PDF in Dateien sichern',
  'Save PDF in Doculoom': 'PDF in Doculoom sichern',
  'Anyone can open it and the pages look the same': 'Jeder kann sie öffnen, und die Seiten sehen gleich aus',
  'The PDF could not be made.': 'Das PDF konnte nicht erstellt werden.',
};

const Map<String, String> ptDocSave = {
  'As a Word file': 'Como arquivo do Word',
  'As a PDF': 'Como PDF',
  'Share as PDF': 'Compartilhar como PDF',
  'Save PDF to Files': 'Salvar o PDF em Arquivos',
  'Save PDF in Doculoom': 'Salvar o PDF no Doculoom',
  'Anyone can open it and the pages look the same': 'Qualquer pessoa abre e as páginas ficam iguais',
  'The PDF could not be made.': 'Não foi possível criar o PDF.',
};

const Map<String, String> arDocSave = {
  'As a Word file': 'كملف Word',
  'As a PDF': 'كملف PDF',
  'Share as PDF': 'مشاركة كملف PDF',
  'Save PDF to Files': 'حفظ PDF في الملفات',
  'Save PDF in Doculoom': 'حفظ PDF في Doculoom',
  'Anyone can open it and the pages look the same': 'يمكن لأي شخص فتحه وتبقى الصفحات كما هي',
  'The PDF could not be made.': 'تعذّر إنشاء ملف PDF.',
};

const Map<String, String> urDocSave = {
  'As a Word file': 'Word فائل کے طور پر',
  'As a PDF': 'PDF کے طور پر',
  'Share as PDF': 'PDF کے طور پر شیئر کریں',
  'Save PDF to Files': 'PDF کو فائلز میں محفوظ کریں',
  'Save PDF in Doculoom': 'PDF کو Doculoom میں محفوظ کریں',
  'Anyone can open it and the pages look the same': 'کوئی بھی اسے کھول سکتا ہے اور صفحات ویسے ہی رہتے ہیں',
  'The PDF could not be made.': 'PDF نہیں بن سکی۔',
};

const Map<String, String> zhDocSave = {
  'As a Word file': 'Word 文件',
  'As a PDF': 'PDF 文件',
  'Share as PDF': '以 PDF 分享',
  'Save PDF to Files': '将 PDF 存到“文件”',
  'Save PDF in Doculoom': '将 PDF 存到 Doculoom',
  'Anyone can open it and the pages look the same': '任何人都能打开，页面样式保持不变',
  'The PDF could not be made.': '无法生成 PDF。',
};

const Map<String, String> jaDocSave = {
  'As a Word file': 'Wordファイルとして',
  'As a PDF': 'PDFとして',
  'Share as PDF': 'PDFで共有',
  'Save PDF to Files': 'PDFを「ファイル」に保存',
  'Save PDF in Doculoom': 'PDFをDoculoomに保存',
  'Anyone can open it and the pages look the same': '誰でも開けて、ページの見た目も変わりません',
  'The PDF could not be made.': 'PDFを作成できませんでした。',
};

const Map<String, String> knDocSave = {
  'As a Word file': 'Word ಫೈಲ್ ಆಗಿ',
  'As a PDF': 'PDF ಆಗಿ',
  'Share as PDF': 'PDF ಆಗಿ ಹಂಚಿಕೊಳ್ಳಿ',
  'Save PDF to Files': 'PDF ಅನ್ನು ಫೈಲ್‌ಗಳಲ್ಲಿ ಉಳಿಸಿ',
  'Save PDF in Doculoom': 'PDF ಅನ್ನು Doculoom ನಲ್ಲಿ ಉಳಿಸಿ',
  'Anyone can open it and the pages look the same': 'ಯಾರಾದರೂ ತೆರೆಯಬಹುದು, ಪುಟಗಳು ಒಂದೇ ರೀತಿ ಕಾಣುತ್ತವೆ',
  'The PDF could not be made.': 'PDF ಮಾಡಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ.',
};

const Map<String, String> mrDocSave = {
  'As a Word file': 'Word फाइल म्हणून',
  'As a PDF': 'PDF म्हणून',
  'Share as PDF': 'PDF म्हणून शेअर करा',
  'Save PDF to Files': 'PDF फाइल्समध्ये सेव्ह करा',
  'Save PDF in Doculoom': 'PDF Doculoom मध्ये सेव्ह करा',
  'Anyone can open it and the pages look the same': 'कोणीही उघडू शकतो आणि पाने तशीच दिसतात',
  'The PDF could not be made.': 'PDF तयार करता आली नाही.',
};

const Map<String, String> taDocSave = {
  'As a Word file': 'Word கோப்பாக',
  'As a PDF': 'PDF ஆக',
  'Share as PDF': 'PDF ஆகப் பகிர்',
  'Save PDF to Files': 'PDF-ஐ கோப்புகளில் சேமி',
  'Save PDF in Doculoom': 'PDF-ஐ Doculoom-ல் சேமி',
  'Anyone can open it and the pages look the same': 'யார் வேண்டுமானாலும் திறக்கலாம், பக்கங்கள் அப்படியே இருக்கும்',
  'The PDF could not be made.': 'PDF உருவாக்க முடியவில்லை.',
};

const Map<String, String> teDocSave = {
  'As a Word file': 'Word ఫైల్‌గా',
  'As a PDF': 'PDFగా',
  'Share as PDF': 'PDFగా షేర్ చేయండి',
  'Save PDF to Files': 'PDFని ఫైల్స్‌లో సేవ్ చేయండి',
  'Save PDF in Doculoom': 'PDFని Doculoomలో సేవ్ చేయండి',
  'Anyone can open it and the pages look the same': 'ఎవరైనా తెరవవచ్చు, పేజీలు అలాగే కనిపిస్తాయి',
  'The PDF could not be made.': 'PDF తయారు చేయలేకపోయాం.',
};

const Map<String, String> mlDocSave = {
  'As a Word file': 'Word ഫയലായി',
  'As a PDF': 'PDF ആയി',
  'Share as PDF': 'PDF ആയി പങ്കിടുക',
  'Save PDF to Files': 'PDF ഫയലുകളിൽ സേവ് ചെയ്യുക',
  'Save PDF in Doculoom': 'PDF Doculoom-ൽ സേവ് ചെയ്യുക',
  'Anyone can open it and the pages look the same': 'ആർക്കും തുറക്കാം, പേജുകൾ അതുപോലെ തന്നെ കാണും',
  'The PDF could not be made.': 'PDF ഉണ്ടാക്കാൻ കഴിഞ്ഞില്ല.',
};

const Map<String, String> itDocSave = {
  'As a Word file': 'Come file Word',
  'As a PDF': 'Come PDF',
  'Share as PDF': 'Condividi come PDF',
  'Save PDF to Files': 'Salva il PDF in File',
  'Save PDF in Doculoom': 'Salva il PDF in Doculoom',
  'Anyone can open it and the pages look the same': 'Chiunque può aprirlo e le pagine restano uguali',
  'The PDF could not be made.': 'Impossibile creare il PDF.',
};

const Map<String, String> nlDocSave = {
  'As a Word file': 'Als Word-bestand',
  'As a PDF': 'Als pdf',
  'Share as PDF': 'Delen als pdf',
  'Save PDF to Files': 'Pdf opslaan in Bestanden',
  'Save PDF in Doculoom': 'Pdf opslaan in Doculoom',
  'Anyone can open it and the pages look the same': 'Iedereen kan het openen en de pagina’s zien er hetzelfde uit',
  'The PDF could not be made.': 'De pdf kon niet worden gemaakt.',
};

const Map<String, String> plDocSave = {
  'As a Word file': 'Jako plik Word',
  'As a PDF': 'Jako PDF',
  'Share as PDF': 'Udostępnij jako PDF',
  'Save PDF to Files': 'Zapisz PDF w Plikach',
  'Save PDF in Doculoom': 'Zapisz PDF w Doculoom',
  'Anyone can open it and the pages look the same': 'Każdy może go otworzyć, a strony wyglądają tak samo',
  'The PDF could not be made.': 'Nie udało się utworzyć PDF.',
};

const Map<String, String> trDocSave = {
  'As a Word file': 'Word dosyası olarak',
  'As a PDF': 'PDF olarak',
  'Share as PDF': 'PDF olarak paylaş',
  'Save PDF to Files': 'PDF’yi Dosyalar’a kaydet',
  'Save PDF in Doculoom': 'PDF’yi Doculoom’a kaydet',
  'Anyone can open it and the pages look the same': 'Herkes açabilir, sayfalar aynı görünür',
  'The PDF could not be made.': 'PDF oluşturulamadı.',
};

const Map<String, String> ruDocSave = {
  'As a Word file': 'Как файл Word',
  'As a PDF': 'Как PDF',
  'Share as PDF': 'Поделиться как PDF',
  'Save PDF to Files': 'Сохранить PDF в «Файлы»',
  'Save PDF in Doculoom': 'Сохранить PDF в Doculoom',
  'Anyone can open it and the pages look the same': 'Откроет любой, страницы выглядят одинаково',
  'The PDF could not be made.': 'Не удалось создать PDF.',
};
