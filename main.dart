import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// --- MODEL DATA ---
class Polozka {
  String id;
  String nazev;
  int pocet;
  bool jeZakladni, koupeno;

  Polozka({
    required this.id,
    required this.nazev,
    this.pocet = 0,
    this.jeZakladni = false,
    this.koupeno = false,
  });

  factory Polozka.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Polozka(
      id: doc.id,
      nazev: data['nazev'] ?? '',
      pocet: data['pocet'] ?? 0,
      jeZakladni: data['jeZakladni'] ?? false,
      koupeno: data['koupeno'] ?? false,
    );
  }
}

// --- MAIN ---
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyBUAg69cYAF_dH2NsXq3hzVjDVBjLTkiHs",
      authDomain: "nakupni-seznam-3ede0.firebaseapp.com",
      projectId: "nakupni-seznam-3ede0",
      storageBucket: "nakupni-seznam-3ede0.firebasestorage.app",
      messagingSenderId: "14186968360",
      appId: "1:14186968360:web:67fdb39935df9827e34c1d",
      measurementId: "G-24W645F1K5",
    )
  );
  
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false, 
    home: NakupniSeznam()
  ));
}

// --- UI / LOGIKA ---
class NakupniSeznam extends StatefulWidget {
  const NakupniSeznam({super.key});
  @override
  State<NakupniSeznam> createState() => _NakupniSeznamState();
}

class _NakupniSeznamState extends State<NakupniSeznam> {
  final _nazevCtrl = TextEditingController();
  final _pocetCtrl = TextEditingController();
  final _poznamkaCtrl = TextEditingController();
  
  final CollectionReference _kolekcePolozek = FirebaseFirestore.instance.collection('polozky');
  final DocumentReference _refPoznamky = FirebaseFirestore.instance.collection('nastaveni').doc('poznamka');

  @override
  void initState() {
    super.initState();
    _inicializovatZakladniPolozky();
    // Načtení poznámek z databáze při startu
    _refPoznamky.get().then((doc) {
      if (doc.exists) {
        setState(() {
          _poznamkaCtrl.text = (doc.data() as Map)['text'] ?? '';
        });
      }
    });
  }

  Future<void> _inicializovatZakladniPolozky() async {
    final snapshot = await _kolekcePolozek.get();
    if (snapshot.docs.isEmpty) {
      final zakladniData = [
        {'nazev': 'Brambory', 'jeZakladni': true},
        {'nazev': 'Vejce', 'jeZakladni': true},
        {'nazev': 'Chleba', 'jeZakladni': true},
        {'nazev': 'Mléko', 'jeZakladni': true},
        {'nazev': 'Máslo', 'jeZakladni': true},
      ];

      for (var polozka in zakladniData) {
        await _kolekcePolozek.add({
          'nazev': polozka['nazev'],
          'pocet': 0,
          'jeZakladni': polozka['jeZakladni'],
          'koupeno': false,
          'casVytvoreni': FieldValue.serverTimestamp(),
        });
      }
    }
  }

  // --- NOVÁ FUNKCE RESTART ---
  Future<void> _restartSeznam() async {
    final snapshot = await _kolekcePolozek.get();
    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['jeZakladni'] == true) {
        // Základní věci jen vynulujeme
        await doc.reference.update({'pocet': 0, 'koupeno': false});
      } else {
        // Vlastní přidané věci smažeme
        await doc.reference.delete();
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seznam byl restartován.'))
    );
  }

  @override
  void dispose() {
    _nazevCtrl.dispose();
    _pocetCtrl.dispose();
    _poznamkaCtrl.dispose();
    super.dispose();
  }

  void _pridat() {
    final nazev = _nazevCtrl.text.trim();
    final pocet = int.tryParse(_pocetCtrl.text) ?? 0;
    
    if (nazev.isEmpty || pocet <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zadejte název a platný počet.'))
      );
      return;
    }

    _kolekcePolozek.add({
      'nazev': nazev,
      'pocet': pocet,
      'jeZakladni': false,
      'koupeno': false,
      'casVytvoreni': FieldValue.serverTimestamp(),
    });

    _nazevCtrl.clear();
    _pocetCtrl.clear();
    FocusScope.of(context).unfocus();
  }

  void _zmena(Polozka p, int zmenaPocet) {
    int novyPocet = (p.pocet + zmenaPocet).clamp(0, 999);
    bool noveKoupeno = (novyPocet > 0) ? false : p.koupeno;

    _kolekcePolozek.doc(p.id).update({
      'pocet': novyPocet,
      'koupeno': noveKoupeno,
    });
  }

  void _smazat(String id) {
    _kolekcePolozek.doc(id).delete();
  }

  void _zmenaKoupeno(Polozka p, bool koupeno) {
    _kolekcePolozek.doc(p.id).update({'koupeno': koupeno});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Nákupní seznam', style: TextStyle(color: Colors.black)), 
        backgroundColor: Colors.white, 
        elevation: 0, 
        centerTitle: true,
        // PŘIDÁNO TLAČÍTKO RESTART
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.redAccent),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Restartovat seznam?'),
                  content: const Text('Všechny vlastní položky budou smazány a základní vynulovány.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Zrušit')),
                    TextButton(onPressed: () { _restartSeznam(); Navigator.pop(ctx); }, child: const Text('Restartovat', style: TextStyle(color: Colors.red))),
                  ],
                )
              );
            },
          )
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              children: [
                // radek pro pridavani
                Row(
                  children: [
                    Expanded(flex: 3, child: TextField(controller: _nazevCtrl, decoration: const InputDecoration(hintText: 'Vlastní položka...'))),
                    const SizedBox(width: 15),
                    Expanded(flex: 1, child: TextField(controller: _pocetCtrl, decoration: const InputDecoration(hintText: 'Ks'), keyboardType: TextInputType.number)),
                    IconButton(icon: const Icon(Icons.add_box, size: 36, color: Colors.black87), onPressed: _pridat),
                  ],
                ),
                const SizedBox(height: 20),
                // Seznam polozek
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _kolekcePolozek.orderBy('casVytvoreni').snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return const Center(child: Text('Něco se pokazilo'));
                      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                      final seznam = snapshot.data!.docs.map((doc) => Polozka.fromFirestore(doc)).toList();

                      return ListView.separated(
                        itemCount: seznam.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.black12),
                        itemBuilder: (c, i) {
                          final p = seznam[i];
                          final aktivni = p.pocet > 0 && !p.koupeno;
                          
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: 24, 
                                  child: Checkbox(
                                    value: p.koupeno, 
                                    activeColor: Colors.black, 
                                    onChanged: p.pocet > 0 ? (v) => _zmenaKoupeno(p, v!) : null
                                  )
                                ),
                                const Text('v košíku', style: TextStyle(fontSize: 9)),
                              ],
                            ),
                            title: Text(p.nazev, style: TextStyle(
                              decoration: p.koupeno ? TextDecoration.lineThrough : null, 
                              color: aktivni ? Colors.black : Colors.black45, 
                              fontWeight: p.jeZakladni ? FontWeight.bold : FontWeight.normal
                            )),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(icon: const Icon(Icons.remove, size: 20), onPressed: () => _zmena(p, -1)),
                                SizedBox(width: 25, child: Text('${p.pocet}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))),
                                IconButton(icon: const Icon(Icons.add, size: 20), onPressed: () => _zmena(p, 1)),
                                if (!p.jeZakladni) 
                                  IconButton(icon: const Icon(Icons.close, size: 20, color: Colors.red), onPressed: () => _smazat(p.id)) 
                                else 
                                  const SizedBox(width: 40),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                // SEKCE PRO POZNÁMKY
                const Divider(height: 40),
                TextField(
                  controller: _poznamkaCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Poznámky k nákupu zde',
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  onChanged: (text) {
                    // Automatické ukládání při psaní
                    _refPoznamky.set({'text': text});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}