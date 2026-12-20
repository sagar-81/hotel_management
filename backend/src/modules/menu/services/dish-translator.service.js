const DISH_WORD_MAP = {
  paneer: 'पनीर',
  tikka: 'टिक्का',
  masala: 'मसाला',
  butter: 'बटर',
  dal: 'दाल',
  tadka: 'तडका',
  fry: 'फ्राय',
  jeera: 'जीरा',
  rice: 'राईस',
  biryani: 'बिर्याणी',
  veg: 'व्हेज',
  nonveg: 'नॉन-व्हेज',
  chicken: 'चिकन',
  mutton: 'मटण',
  fish: 'फिश',
  egg: 'अंडा',
  kolhapuri: 'कोल्हापुरी',
  hyderabadi: 'हैदराबादी',
  korma: 'कोरमा',
  kadai: 'कढाई',
  palak: 'पालक',
  matar: 'मटर',
  aloo: 'आलू',
  gobi: 'गोबी',
  chana: 'चना',
  chole: 'छोले',
  bhature: 'भटूरे',
  roti: 'रोटी',
  chapati: 'चपाती',
  bhakri: 'भाकरी',
  jowar: 'ज्वारी',
  bajra: 'बाजरी',
  naan: 'नान',
  garlic: 'लसूण',
  paratha: 'पराठा',
  kulcha: 'कुलचा',
  thali: 'थाळी',
  special: 'स्पेशल',
  maharashtrian: 'महाराष्ट्रीयन',
  misal: 'मिसळ',
  pav: 'पाव',
  bhaji: 'भाजी',
  vada: 'वडा',
  samosa: 'समोसा',
  poha: 'पोहे',
  kanda: 'कांदा',
  upma: 'उपमा',
  idli: 'इडली',
  dosa: 'डोसा',
  uttapam: 'उत्तप्पा',
  medu: 'मेदू',
  chai: 'चहा',
  tea: 'चहा',
  coffee: 'कॉफी',
  cold: 'कोल्ड',
  hot: 'गरम',
  lassi: 'लस्सी',
  chaas: 'ताक',
  buttermilk: 'ताक',
  water: 'पाणी',
  bottle: 'बाटली',
  papad: 'पापड',
  roasted: 'रोस्टेड',
  raita: 'रायता',
  salad: 'कोशिंबीर',
  curd: 'दही',
  dahi: 'दही',
  gulab: 'गुलाब',
  jamun: 'जामुन',
  rasgulla: 'रसगुल्ला',
  sweet: 'गोड',
  ice: 'आईस',
  cream: 'क्रीम',
  noodles: 'नूडल्स',
  hakka: 'हक्का',
  manchurian: 'मंचुरियन',
  fried: 'फ्राइड',
  soup: 'सूप',
  tomato: 'टोमॅटो',
  sweetcorn: 'स्वीट कॉर्न',
  mushroom: 'मशरूम',
  shev: 'शेव',
  pithla: 'पिठलं',
  bharit: 'भरीत',
  zunka: 'झुणका',
  thecha: 'ठेचा',
  solkadhi: 'सोलकढी',
  puri: 'पुरी',
  shrikhand: 'श्रीखंड',
  basundi: 'बासुंदी',
  puran: 'पुरण',
  poli: 'पोळी',
};

function transliterateWord(word) {
  const lower = word.toLowerCase().replace(/[^a-z0-9]/g, '');
  if (!lower) return word;
  if (DISH_WORD_MAP[lower]) return DISH_WORD_MAP[lower];
  return word;
}

function translateDishToLocal(name) {
  const clean = String(name || '').trim();
  if (!clean) return { nameLocal: '', translatedWords: 0 };

  const tokens = clean.split(/\s+/);
  let translatedWords = 0;
  const out = tokens.map((tok) => {
    const cleanTok = tok.toLowerCase().replace(/[^a-z0-9-]/g, '');
    if (DISH_WORD_MAP[cleanTok]) {
      translatedWords++;
      return DISH_WORD_MAP[cleanTok];
    }
    return transliterateWord(tok);
  });

  return {
    nameLocal: out.join(' '),
    translatedWords,
  };
}

module.exports = { translateDishToLocal, DISH_WORD_MAP };
