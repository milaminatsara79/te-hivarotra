import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
  );

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  runApp(const RentabiliteLibreApp());
}

class RentabiliteLibreApp extends StatelessWidget {
  const RentabiliteLibreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simulateur Universel Vendeur',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const SimulateurLibreWizard(),
    );
  }
}

class LigneDepense {
  final TextEditingController nomController;
  final TextEditingController montantController;

  LigneDepense({String nom = '', String montant = ''})
    : nomController = TextEditingController(text: nom),
      montantController = TextEditingController(text: montant);

  double get valeur => double.tryParse(montantController.text) ?? 0;

  Map<String, dynamic> toJson() => {
    'nom': nomController.text,
    'montant': montantController.text,
  };

  factory LigneDepense.fromJson(Map<String, dynamic> json) =>
      LigneDepense(nom: json['nom'] ?? '', montant: json['montant'] ?? '0');

  void dispose() {
    nomController.dispose();
    montantController.dispose();
  }
}

class SimulateurLibreWizard extends StatefulWidget {
  const SimulateurLibreWizard({super.key});

  @override
  State<SimulateurLibreWizard> createState() => _SimulateurLibreWizardState();
}

class _SimulateurLibreWizardState extends State<SimulateurLibreWizard> {
  int _currentStep = 0;
  final GlobalKey _graphKey = GlobalKey();

  final _projetController = TextEditingController(text: 'Pistaches en sachet');

  final List<String> _unitesDisponibles = [
    'unité',
    'assiette',
    'bol',
    'bouteille',
    'verre',
    'pot',
    'flacon',
    'sachet',
    'carton',
    'pièce',
    'paire',
    'autre...',
  ];
  String _uniteSelectionnee = 'sachet';
  final _autreUniteController = TextEditingController();

  List<LigneDepense> _chargesVariables = [];
  List<LigneDepense> _chargesFixes = [];
  final List<Map<String, dynamic>> _projetsSauvegardes = [];

  final _produitController = TextEditingController(text: '30');
  final _prixController = TextEditingController(text: '500');

  double _nombreProduits = 30;
  double _prixVente = 500;
  double _maxSliderProduit = 100;
  double _maxSliderPrix = 2000;

  @override
  void initState() {
    super.initState();
    _chargerExemple('Pistaches');
  }

  String get unite {
    if (_uniteSelectionnee == 'autre...') {
      final custom = _autreUniteController.text.trim();
      return custom.isEmpty ? 'unité' : custom;
    }
    return _uniteSelectionnee;
  }

  void _appliquerUnite(String u) {
    if (_unitesDisponibles.contains(u) && u != 'autre...') {
      _uniteSelectionnee = u;
      _autreUniteController.clear();
    } else {
      _uniteSelectionnee = 'autre...';
      _autreUniteController.text = u;
    }
  }

  void _sauvegarderProjetActuel() {
    final nomProjet = _projetController.text.trim().isEmpty
        ? 'Projet sans nom'
        : _projetController.text.trim();

    final nouveauProjet = {
      'nom': nomProjet,
      'unite': unite,
      'variables': _chargesVariables.map((e) => e.toJson()).toList(),
      'fixes': _chargesFixes.map((e) => e.toJson()).toList(),
      'produit': _nombreProduits,
      'prix': _prixVente,
    };

    setState(() {
      _projetsSauvegardes.removeWhere((p) => p['nom'] == nomProjet);
      _projetsSauvegardes.insert(0, nouveauProjet);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✅ Projet "$nomProjet" ajouté à la liste !'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  void _appliquerDonneesProjet(Map<String, dynamic> data) {
    for (var l in _chargesVariables) {
      l.dispose();
    }
    for (var l in _chargesFixes) {
      l.dispose();
    }

    setState(() {
      _projetController.text = data['nom'] ?? '';
      _appliquerUnite(data['unite'] ?? 'unité');
      _chargesVariables = (data['variables'] as List)
          .map((e) => LigneDepense.fromJson(e))
          .toList();
      _chargesFixes = (data['fixes'] as List)
          .map((e) => LigneDepense.fromJson(e))
          .toList();
      final qte = (data['produit'] ?? 10) as num;
      final px = (data['prix'] ?? 500) as num;
      _definirProduitEtPrix(qte.toDouble(), px.toDouble());
    });
  }

  Future<void> _afficherImageGraphique() async {
    try {
      RenderRepaintBoundary? boundary =
          _graphKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Image du graphique générée'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.memory(pngBytes),
              const SizedBox(height: 8),
              const Text(
                'Capture prête pour exportation ou impression.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erreur image : $e')));
      }
    }
  }

  void _chargerExemple(String type) {
    for (var l in _chargesVariables) {
      l.dispose();
    }
    for (var l in _chargesFixes) {
      l.dispose();
    }

    setState(() {
      if (type == 'Assiettes de frites') {
        _projetController.text = 'Assiettes de frites';
        _appliquerUnite('assiette');
        _chargesVariables = [
          LigneDepense(nom: 'Pommes de terre (15 kg)', montant: '25000'),
          LigneDepense(nom: 'Huile de friture (5L)', montant: '35000'),
          LigneDepense(nom: 'Ketchup, Mayonnaise & Moutarde', montant: '15000'),
          LigneDepense(
            nom: 'Barquettes / Assiettes & Serviettes',
            montant: '10000',
          ),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Gaz / Charbon & Matériel', montant: '10000'),
          LigneDepense(nom: 'Affiches & Location stand', montant: '5000'),
        ];
        _definirProduitEtPrix(80, 2000);
      } else if (type == 'Soupe spéciale') {
        _projetController.text = 'Soupe spéciale du quartier';
        _appliquerUnite('bol');
        _chargesVariables = [
          LigneDepense(nom: 'Nouilles fraîches & Farine', montant: '12000'),
          LigneDepense(nom: 'Viande, Boulettes & Œufs', montant: '25000'),
          LigneDepense(nom: 'Légumes, Ciboulette & Épices', montant: '8000'),
          LigneDepense(nom: 'Bols jetables & Cuillères', montant: '7000'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Charbon de bois', montant: '4000'),
          LigneDepense(nom: 'Transport & Installation', montant: '4000'),
        ];
        _definirProduitEtPrix(40, 2500);
      } else if (type == 'Jus de citron') {
        _projetController.text = 'Jus de citron frais';
        _appliquerUnite('verre');
        _chargesVariables = [
          LigneDepense(nom: 'Citrons frais', montant: '2000'),
          LigneDepense(nom: 'Sucre & Eau potable', montant: '1500'),
          LigneDepense(nom: 'Verres & Glaçons', montant: '1500'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Transport / Glacière', montant: '500'),
        ];
        _definirProduitEtPrix(25, 300);
      } else if (type == 'Yaourt maison') {
        _projetController.text = 'Yaourt fait maison';
        _appliquerUnite('pot');
        _chargesVariables = [
          LigneDepense(nom: 'Lait frais (3L)', montant: '7500'),
          LigneDepense(nom: 'Ferment & Sucre', montant: '2000'),
          LigneDepense(nom: 'Pots avec couvercles', montant: '3000'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Gaz / Électricité cuisson', montant: '1000'),
          LigneDepense(nom: 'Déplacement', montant: '1000'),
        ];
        _definirProduitEtPrix(20, 1000);
      } else if (type == 'Beignets banane') {
        _projetController.text = 'Beignets de banane';
        _appliquerUnite('pièce');
        _chargesVariables = [
          LigneDepense(nom: 'Bananes mûres', montant: '3000'),
          LigneDepense(nom: 'Farine & Sucre', montant: '2500'),
          LigneDepense(nom: 'Huile de friture', montant: '3000'),
          LigneDepense(nom: 'Sachets papier', montant: '500'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Charbon / Bois', montant: '1000'),
          LigneDepense(nom: 'Ticket place', montant: '500'),
        ];
        _definirProduitEtPrix(60, 250);
      } else if (type == 'Boucles d\'oreilles') {
        _projetController.text = 'Boucles d\'oreilles artisanales';
        _appliquerUnite('paire');
        _chargesVariables = [
          LigneDepense(nom: 'Perles, raphia & fils', montant: '8000'),
          LigneDepense(nom: 'Crochets & fermoirs', montant: '4000'),
          LigneDepense(nom: 'Cartons de présentation', montant: '2000'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Transport marché artisanal', montant: '2000'),
          LigneDepense(nom: 'Emplacement stand', montant: '3000'),
        ];
        _definirProduitEtPrix(12, 3000);
      } else if (type == 'Vierge') {
        _projetController.text = '';
        _appliquerUnite('unité');
        _chargesVariables = [
          LigneDepense(nom: 'Matière première 1', montant: '0'),
        ];
        _chargesFixes = [LigneDepense(nom: 'Frais d\'achat', montant: '0')];
        _definirProduitEtPrix(10, 500);
      } else {
        _projetController.text = 'Pistaches grillées en sachet';
        _appliquerUnite('sachet');
        _chargesVariables = [
          LigneDepense(nom: '1 kg pistaches crues', montant: '6000'),
          LigneDepense(nom: 'Sel & épices', montant: '500'),
          LigneDepense(nom: 'Rouleau sachets + bougie', montant: '1000'),
        ];
        _chargesFixes = [
          LigneDepense(nom: 'Frais de déplacement', montant: '1000'),
          LigneDepense(nom: 'Ticket marché / kiosque', montant: '500'),
        ];
        _definirProduitEtPrix(30, 500);
      }
    });
  }

  void _definirProduitEtPrix(double produit, double prix) {
    _nombreProduits = produit;
    _prixVente = prix;
    _produitController.text = produit.round().toString();
    _prixController.text = prix.round().toString();
    _maxSliderProduit = (produit * 2.5).clamp(50, 10000);
    _maxSliderPrix = (prix * 2.5).clamp(500, 500000);
  }

  double get totalChargesVariables =>
      _chargesVariables.fold(0, (sum, item) => sum + item.valeur);
  double get totalChargesFixes =>
      _chargesFixes.fold(0, (sum, item) => sum + item.valeur);
  double get depenseTotale => totalChargesVariables + totalChargesFixes;
  double get coutParUnite =>
      _nombreProduits > 0 ? depenseTotale / _nombreProduits : 0;
  double? get seuilArticlesX =>
      _prixVente <= 0 ? null : depenseTotale / _prixVente;
  double get recetteTotaleProduit => _nombreProduits * _prixVente;
  double get beneficeNetFinal => recetteTotaleProduit - depenseTotale;

  @override
  void dispose() {
    _projetController.dispose();
    _autreUniteController.dispose();
    _produitController.dispose();
    _prixController.dispose();
    for (var l in _chargesVariables) {
      l.dispose();
    }
    for (var l in _chargesFixes) {
      l.dispose();
    }
    super.dispose();
  }

  void _ouvrirMesProjetsSauvegardes() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              bottom: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '📂 Mes Projets Enregistrés',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    if (_projetsSauvegardes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Text('Aucun projet enregistré pour le moment.'),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _projetsSauvegardes.length,
                          itemBuilder: (context, index) {
                            final proj = _projetsSauvegardes[index];
                            final qte = (proj['produit'] ?? 0) as num;
                            return ListTile(
                              leading: const Icon(
                                Icons.folder_special,
                                color: Colors.teal,
                              ),
                              title: Text(
                                proj['nom'] ?? 'Sans nom',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${qte.round()} ${proj['unite']}s à ${(proj['prix'] as num).round()} Ar',
                              ),
                              onTap: () {
                                _appliquerDonneesProjet(proj);
                                Navigator.pop(context);
                              },
                              trailing: IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  setState(
                                    () => _projetsSauvegardes.removeAt(index),
                                  );
                                  setModalState(() {});
                                },
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Te-hivarotra...', style: TextStyle(fontSize: 20)),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Sauvegarder ce projet',
            onPressed: _sauvegarderProjetActuel,
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Mes projets enregistrés',
            onPressed: _ouvrirMesProjetsSauvegardes,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.lightbulb_outline),
            tooltip: 'Exemples rapides',
            onSelected: _chargerExemple,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'Vierge',
                child: Text('📝 Nouveau projet vierge'),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'Pistaches',
                child: Text('🥜 Pistaches en sachet'),
              ),
              PopupMenuItem(
                value: 'Jus de citron',
                child: Text('🍋 Jus de citron (verre)'),
              ),
              PopupMenuItem(
                value: 'Yaourt maison',
                child: Text('🥛 Yaourt maison (pot)'),
              ),
              PopupMenuItem(
                value: 'Beignets banane',
                child: Text('🍌 Beignets de banane'),
              ),
              PopupMenuItem(
                value: 'Boucles d\'oreilles',
                child: Text('💍 Boucles d\'oreilles'),
              ),
              PopupMenuItem(
                value: 'Assiettes de frites',
                child: Text('🍟 Assiettes de frites'),
              ),
              PopupMenuItem(
                value: 'Soupe spéciale',
                child: Text('🍜 Soupe spéciale (bol)'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('1.Coût de revient ?'),
                      icon: Icon(Icons.edit_note),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('2.Prix & Produit'),
                      icon: Icon(Icons.sell),
                    ),
                    ButtonSegment(
                      value: 2,
                      label: Text('3.Graphe analysis'),
                      icon: Icon(Icons.show_chart),
                    ),
                  ],
                  selected: {_currentStep},
                  onSelectionChanged: (Set<int> newSelection) {
                    setState(() => _currentStep = newSelection.first);
                  },
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _currentStep,
                  children: [
                    _buildEcranDepenses(),
                    _buildEcranProductionVente(),
                    _buildEcranGraphique(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEcranDepenses() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _projetController,
                decoration: const InputDecoration(
                  labelText: 'Nom du produit vendu',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                value: _uniteSelectionnee,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unité',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                ),
                items: _unitesDisponibles.map((String u) {
                  return DropdownMenuItem<String>(
                    value: u,
                    child: Text(u, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  if (newValue != null) {
                    setState(() => _uniteSelectionnee = newValue);
                  }
                },
              ),
            ),
          ],
        ),
        if (_uniteSelectionnee == 'autre...') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _autreUniteController,
            decoration: const InputDecoration(
              labelText: 'Précisez votre unité personnalisée',
              hintText: 'ex: gobelet, paquet, barquette...',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Matières & Emballages',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _chargesVariables.add(LigneDepense())),
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        ..._chargesVariables.asMap().entries.map((entry) {
          int idx = entry.key;
          LigneDepense ligne = entry.value;
          return _buildLigneEditable(
            ligne: ligne,
            hintNom: 'Ingrédient ou emballage',
            onDelete: _chargesVariables.length > 1
                ? () => setState(() {
                    ligne.dispose();
                    _chargesVariables.removeAt(idx);
                  })
                : null,
          );
        }),
        const Divider(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Frais Fixes (Transport, place...)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _chargesFixes.add(LigneDepense())),
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        ..._chargesFixes.asMap().entries.map((entry) {
          int idx = entry.key;
          LigneDepense ligne = entry.value;
          return _buildLigneEditable(
            ligne: ligne,
            hintNom: 'Frais fixe (transport, ticket...)',
            onDelete: () => setState(() {
              ligne.dispose();
              _chargesFixes.removeAt(idx);
            }),
          );
        }),
        const SizedBox(height: 16),
        Card(
          color: Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: [
                Text(
                  'Matières & Emballages : ${totalChargesVariables.toStringAsFixed(0)} Ar',
                ),
                Text(
                  'Frais Fixes : ${totalChargesFixes.toStringAsFixed(0)} Ar',
                ),
                const Divider(),
                Text(
                  'TOTAL DES DÉPENSES : ${depenseTotale.toStringAsFixed(0)} Ar',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.red.shade900,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => setState(() => _currentStep = 1),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Suivant : Quantité et Prix de vente'),
        ),
      ],
    );
  }

  Widget _buildLigneEditable({
    required LigneDepense ligne,
    required String hintNom,
    VoidCallback? onDelete,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: ligne.nomController,
              decoration: InputDecoration(
                hintText: hintNom,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: ligne.montantController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: '0',
                suffixText: 'Ar',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }

  Widget _buildEcranProductionVente() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          'Combien de ${unite}s pouvez-vous fabriquer ?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 150,
              child: TextField(
                controller: _produitController,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  hintText: '999',
                  suffixText: '${unite}s',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                ),
                onChanged: (val) {
                  final parsed = double.tryParse(val);
                  if (parsed != null && parsed >= 1) {
                    setState(() {
                      _nombreProduits = parsed;
                      if (_nombreProduits > _maxSliderProduit) {
                        _maxSliderProduit = _nombreProduits * 1.5;
                      }
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Slider(
                value: _nombreProduits.clamp(1, _maxSliderProduit),
                min: 1,
                max: _maxSliderProduit,
                onChanged: (val) {
                  setState(() {
                    _nombreProduits = val.roundToDouble();
                    _produitController.text = _nombreProduits
                        .round()
                        .toString();
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Prix de vente pour 1 $unite',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 150,
              child: TextField(
                controller: _prixController,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  hintText: '500',
                  suffixText: 'Ar',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                ),
                onChanged: (val) {
                  final parsed = double.tryParse(val);
                  if (parsed != null && parsed >= 1) {
                    setState(() {
                      _prixVente = parsed;
                      if (_prixVente > _maxSliderPrix) {
                        _maxSliderPrix = _prixVente * 1.5;
                      }
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Slider(
                value: _prixVente.clamp(10, _maxSliderPrix),
                min: 10,
                max: _maxSliderPrix,
                onChanged: (val) {
                  setState(() {
                    _prixVente = val.roundToDouble();
                    _prixController.text = _prixVente.round().toString();
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          color: Colors.teal.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Projet : ${_projetController.text.isEmpty ? "Sans nom" : _projetController.text}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Dépense totale à rembourser : ${depenseTotale.toStringAsFixed(0)} Ar',
                ),
                Text(
                  'Coût de revient d\'1 $unite : ${coutParUnite.toStringAsFixed(0)} Ar',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.blue.shade800,
                  ),
                ),
                const Divider(),
                Text(
                  'Estimation de recettes si tous les produits sont vendus : ${recetteTotaleProduit.toStringAsFixed(0)} Ar',
                ),
                Text(
                  beneficeNetFinal >= 0
                      ? 'Bénéfice net estimé : +${beneficeNetFinal.toStringAsFixed(0)} Ar'
                      : 'Perte estimée : ${beneficeNetFinal.toStringAsFixed(0)} Ar',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: beneficeNetFinal >= 0
                        ? Colors.green.shade800
                        : Colors.red.shade800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => setState(() => _currentStep = 2),
          icon: const Icon(Icons.analytics),
          label: const Text('Voir le graphique de rentabilité'),
        ),
      ],
    );
  }

  Widget _buildEcranGraphique() {
    final seuilX = seuilArticlesX;
    final int articlesNecessaires = seuilX != null ? seuilX.ceil() : 0;
    final bool estRentable =
        seuilX != null && articlesNecessaires <= _nombreProduits.round();

    return Column(
      children: [
        Expanded(
          child: RepaintBoundary(
            key: _graphKey,
            child: Container(
              color: Colors.white,
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: estRentable
                        ? Colors.green.shade100
                        : Colors.red.shade100,
                    child: Column(
                      children: [
                        Text(
                          '${_projetController.text} • Seuil : $articlesNecessaires ${unite}s (${depenseTotale.toStringAsFixed(0)} Ar)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          estRentable
                              ? '✅ Rentable dès le ${articlesNecessaires}ème $unite ! Bénéfice max : +${beneficeNetFinal.toStringAsFixed(0)} Ar'
                              : '❌ Produits insuffisants ($articlesNecessaires ${unite}s nécessaires sur ${_nombreProduits.round()})',
                          style: const TextStyle(fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 24, 12),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: RentabiliteGraphPainter(
                          depenseTotale: depenseTotale,
                          prixVente: _prixVente,
                          produitMax: _nombreProduits,
                          seuilX: seuilX,
                          unite: unite,
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8.0),
                    child: Wrap(
                      spacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        _LegendItem(color: Colors.red, label: 'Zone de Perte'),
                        _LegendItem(
                          color: Colors.blue,
                          label: 'Zone de  Bénéfice',
                        ),
                        _LegendItem(color: Colors.deepOrange, label: 'Seuil'),
                        _LegendItem(
                          color: Colors.purple,
                          label: 'Total produits',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sauvegarderProjetActuel,
                  icon: const Icon(Icons.save, size: 18),
                  label: const Text('Sauvegarder'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _afficherImageGraphique,
                  icon: const Icon(Icons.image, size: 18),
                  label: const Text('Aperçu Image'),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            border: Border(top: BorderSide(color: Colors.grey.shade300)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 135,
                    child: Text(
                      'Produit : ${_nombreProduits.round()} ${unite}s',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _nombreProduits.clamp(1, _maxSliderProduit),
                      min: 1,
                      max: _maxSliderProduit,
                      onChanged: (val) {
                        setState(() {
                          _nombreProduits = val.roundToDouble();
                          _produitController.text = _nombreProduits
                              .round()
                              .toString();
                        });
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  SizedBox(
                    width: 135,
                    child: Text(
                      'Prix : ${_prixVente.round()} Ar',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _prixVente.clamp(10, _maxSliderPrix),
                      min: 10,
                      max: _maxSliderPrix,
                      onChanged: (val) {
                        setState(() {
                          _prixVente = val.roundToDouble();
                          _prixController.text = _prixVente.round().toString();
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}

class RentabiliteGraphPainter extends CustomPainter {
  final double depenseTotale;
  final double prixVente;
  final double produitMax;
  final double? seuilX;
  final String unite;

  RentabiliteGraphPainter({
    required this.depenseTotale,
    required this.prixVente,
    required this.produitMax,
    required this.seuilX,
    required this.unite,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftMargin = 54.0;
    const double bottomMargin = 30.0;
    final double graphWidth = size.width - leftMargin;
    final double graphHeight = size.height - bottomMargin;

    double maxX = produitMax * 1.2;
    if (seuilX != null && seuilX! > maxX && seuilX! < produitMax * 2.5) {
      maxX = seuilX! * 1.15;
    }
    if (maxX <= 0) maxX = 10;

    double maxRev = prixVente * maxX;
    double rawMaxY = (depenseTotale > maxRev ? depenseTotale : maxRev) * 1.15;
    if (rawMaxY <= 0) rawMaxY = 3000;

    double stepY = 500;
    while (rawMaxY / stepY > 7) {
      stepY += 500;
    }
    double maxY = (rawMaxY / stepY).ceil() * stepY;

    Offset toCanvas(double x, double y) {
      double px = leftMargin + (x / maxX) * graphWidth;
      double py = graphHeight - (y / maxY) * graphHeight;
      return Offset(px, py);
    }

    final axisPaint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 2.0;

    final gridPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    for (int i = 1; i <= 5; i++) {
      double gx = (maxX / 5) * i;
      Offset pX = toCanvas(gx, 0);
      canvas.drawLine(Offset(pX.dx, 0), Offset(pX.dx, graphHeight), gridPaint);
      _drawText(
        canvas,
        gx.toStringAsFixed(0),
        Offset(pX.dx - 10, graphHeight + 6),
        Colors.black54,
        10,
      );
    }

    for (double gy = stepY; gy <= maxY; gy += stepY) {
      Offset pY = toCanvas(0, gy);
      if (pY.dy >= 0) {
        canvas.drawLine(
          Offset(leftMargin, pY.dy),
          Offset(size.width, pY.dy),
          gridPaint,
        );
        _drawText(
          canvas,
          gy.toStringAsFixed(0),
          Offset(2, pY.dy - 6),
          Colors.black54,
          10,
        );
      }
    }

    canvas.drawLine(
      const Offset(leftMargin, 0),
      Offset(leftMargin, graphHeight),
      axisPaint,
    );
    canvas.drawLine(
      Offset(leftMargin, graphHeight),
      Offset(size.width, graphHeight),
      axisPaint,
    );

    _drawText(
      canvas,
      'Montant (Ar)',
      const Offset(leftMargin + 5, 0),
      Colors.black,
      11,
      bold: true,
    );
    _drawText(
      canvas,
      'Nb ${unite}s',
      Offset(size.width - 65, graphHeight - 16),
      Colors.black,
      11,
      bold: true,
    );
    double finZonePerteX = (seuilX != null && seuilX! < produitMax)
        ? seuilX!
        : produitMax;
    final lossPath = Path()
      ..moveTo(toCanvas(0, 0).dx, toCanvas(0, 0).dy)
      ..lineTo(toCanvas(0, depenseTotale).dx, toCanvas(0, depenseTotale).dy)
      ..lineTo(
        toCanvas(finZonePerteX, depenseTotale).dx,
        toCanvas(finZonePerteX, depenseTotale).dy,
      )
      ..lineTo(
        toCanvas(finZonePerteX, prixVente * finZonePerteX).dx,
        toCanvas(finZonePerteX, prixVente * finZonePerteX).dy,
      )
      ..close();

    _drawHatchedPath(canvas, lossPath, size, Colors.red);

    if (seuilX != null && seuilX! < produitMax) {
      final profitPath = Path()
        ..moveTo(
          toCanvas(seuilX!, depenseTotale).dx,
          toCanvas(seuilX!, depenseTotale).dy,
        )
        ..lineTo(
          toCanvas(produitMax, prixVente * produitMax).dx,
          toCanvas(produitMax, prixVente * produitMax).dy,
        )
        ..lineTo(
          toCanvas(produitMax, depenseTotale).dx,
          toCanvas(produitMax, depenseTotale).dy,
        )
        ..close();

      _drawHatchedPath(canvas, profitPath, size, Colors.blue);
    }

    final expensePaint = Paint()
      ..color = Colors.red
      ..strokeWidth = 2.5;
    canvas.drawLine(
      toCanvas(0, depenseTotale),
      toCanvas(maxX, depenseTotale),
      expensePaint,
    );
    _drawText(
      canvas,
      'Dépenses : ${depenseTotale.toStringAsFixed(0)} Ar',
      Offset(leftMargin + 8, toCanvas(0, depenseTotale).dy - 15),
      Colors.red.shade800,
      10,
      bold: true,
    );

    final revPaint = Paint()
      ..color = Colors.green.shade700
      ..strokeWidth = 2.5;
    canvas.drawLine(toCanvas(0, 0), toCanvas(maxX, prixVente * maxX), revPaint);

    double recetteProduit = prixVente * produitMax;
    Offset endProduitPoint = toCanvas(produitMax, recetteProduit);
    canvas.drawCircle(endProduitPoint, 5, Paint()..color = Colors.purple);
    _drawText(
      canvas,
      'Produit (${produitMax.round()} ${unite}s)',
      Offset(endProduitPoint.dx - 80, endProduitPoint.dy - 18),
      Colors.purple,
      10,
      bold: true,
    );

    if (seuilX != null && seuilX! <= maxX && depenseTotale <= maxY) {
      Offset breakEvenPoint = toCanvas(seuilX!, depenseTotale);

      final dashPaint = Paint()
        ..color = Colors.deepOrange.withOpacity(0.8)
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(breakEvenPoint.dx, graphHeight),
        breakEvenPoint,
        dashPaint,
      );

      canvas.drawCircle(breakEvenPoint, 6, Paint()..color = Colors.deepOrange);
      _drawText(
        canvas,
        'Seuil : ${seuilX!.ceil()} ${unite}s',
        Offset(breakEvenPoint.dx + 6, breakEvenPoint.dy + 6),
        Colors.deepOrange.shade900,
        11,
        bold: true,
      );
    }
  }

  void _drawHatchedPath(Canvas canvas, Path path, Size size, Color color) {
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withOpacity(0.08)
        ..style = PaintingStyle.fill,
    );

    canvas.save();
    canvas.clipPath(path);

    final hatchPaint = Paint()
      ..color = color.withOpacity(0.45)
      ..strokeWidth = 1.3;

    const double step = 8.0;
    for (double d = -size.height; d < size.width + size.height; d += step) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d - size.height, size.height),
        hatchPaint,
      );
    }

    canvas.restore();
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double fontSize, {
    bool bold = false,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant RentabiliteGraphPainter oldDelegate) => true;
}
