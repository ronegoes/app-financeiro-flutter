import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:fl_chart/fl_chart.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: HomePage(),
    );
  }
}

// ================= MODEL =================
class TransactionModel {
  final int? id;
  final String title;
  final double value;
  final String type;
  final String category;

  TransactionModel({
    this.id,
    required this.title,
    required this.value,
    required this.type,
    required this.category,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'value': value,
      'type': type,
      'category': category,
    };
  }
}

// ================= DATABASE =================
class DBHelper {
  static Database? _db;

  Future<Database> get db async {
    _db ??= await initDb();
    return _db!;
  }

  initDb() async {
    String path = p.join(await getDatabasesPath(), 'finance.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''
        CREATE TABLE transactions(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT,
          value REAL,
          type TEXT,
          category TEXT
        )
        ''');
      },
    );
  }

  Future insert(TransactionModel tx) async {
    final dbClient = await db;
    return dbClient.insert('transactions', tx.toMap());
  }

  Future<List<TransactionModel>> getAll() async {
    final dbClient = await db;
    final data = await dbClient.query('transactions');

    return data.map((e) {
      return TransactionModel(
        id: e['id'] as int,
        title: e['title'].toString(),
        value: (e['value'] as num).toDouble(),
        type: e['type'].toString(),
        category: e['category'].toString(),
      );
    }).toList();
  }

  Future delete(int id) async {
    final dbClient = await db;
    return dbClient.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }
}

// ================= HOME =================
class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final db = DBHelper();
  List<TransactionModel> list = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  // 🔄 Carrega dados do banco
  load() async {
    list = await db.getAll();
    setState(() {});
  }

  // ================= CALCULOS =================

  double get totalEntrada =>
      list.where((t) => t.type == 'receita').fold(0, (a, b) => a + b.value);

  double get totalSaida =>
      list.where((t) => t.type == 'despesa').fold(0, (a, b) => a + b.value);

  double get saldo => totalEntrada - totalSaida;

  // ================= CORES =================

  Color getCategoryColor(String category) {
    switch (category) {
      case 'Alimentação':
        return Colors.orange;
      case 'Transporte':
        return Colors.blue;
      case 'Lazer':
        return Colors.purple;
      case 'Contas':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // ================= DADOS DO GRAFICO =================

  Map<String, double> get gastosPorCategoria {
    Map<String, double> data = {};

    for (var t in list) {
      if (t.type == 'despesa') {
        data[t.category] = (data[t.category] ?? 0) + t.value;
      }
    }

    return data;
  }

  // ================= GRAFICO =================

  Widget chart() {
    final data = gastosPorCategoria;

    if (data.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(20),
        child: Text("Sem dados ainda"),
      );
    }

    final total = data.values.fold(0.0, (a, b) => a + b);

    return SizedBox(
      height: 200,
      child: PieChart(
        PieChartData(
          sections: data.entries.map((e) {
            final percent = (e.value / total) * 100;

            return PieChartSectionData(
              value: e.value,
              title: "${e.key}\n${percent.toStringAsFixed(0)}%",
              color: getCategoryColor(e.key),
              radius: 60,
              titleStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
  // ================= RESUMO =================

  Widget buildResumo() {
    return Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          buildCardResumo("Entradas", totalEntrada, Colors.green),
          buildCardResumo("Saídas", totalSaida, Colors.red),
          buildCardResumo("Saldo", saldo, Colors.blue),
        ],
      ),
    );
  }

  Widget buildCardResumo(String title, double value, Color color) {
    return Expanded(
      child: Card(
        margin: EdgeInsets.symmetric(horizontal: 5),
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              Text(title, style: TextStyle(color: Colors.grey)),
              SizedBox(height: 5),
              Text(
                "R\$ ${value.toStringAsFixed(2)}",
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= DIALOG =================

  void addDialog() {
    String title = '';
    String value = '';
    String type = 'despesa';
    String category = 'Outros';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Nova Transação'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(onChanged: (v) => title = v),
                  TextField(
                    keyboardType: TextInputType.number,
                    onChanged: (v) => value = v,
                  ),
                  DropdownButton(
                    value: type,
                    items: ['receita', 'despesa']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => type = v!),
                  ),
                  DropdownButton(
                    value: category,
                    items:
                        [
                              'Alimentação',
                              'Transporte',
                              'Lazer',
                              'Contas',
                              'Outros',
                            ]
                            .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)),
                            )
                            .toList(),
                    onChanged: (v) => setState(() => category = v!),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    final parsed = double.tryParse(value.replaceAll(',', '.'));

                    if (parsed == null || title.isEmpty) return;

                    await db.insert(
                      TransactionModel(
                        title: title,
                        value: parsed,
                        type: type,
                        category: category,
                      ),
                    );

                    Navigator.pop(context);
                    load();
                  },
                  child: Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ================= DELETE =================

  void confirmDelete(int id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Excluir"),
        content: Text("Deseja excluir essa transação?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancelar"),
          ),
          TextButton(
            onPressed: () async {
              await db.delete(id);
              Navigator.pop(context);
              load();
            },
            child: Text("Excluir", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Financeiro Premium')),

      floatingActionButton: FloatingActionButton(
        onPressed: addDialog,
        child: Icon(Icons.add),
      ),

      body: Column(
        children: [
          buildResumo(), // 💰 cards

          chart(), // 📊 gráfico

          Expanded(
            child: ListView(
              children: list.map((e) {
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: getCategoryColor(e.category),
                    child: Icon(Icons.category, color: Colors.white),
                  ),
                  title: Text(e.title),
                  subtitle: Text(e.category),

                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "R\$ ${e.value.toStringAsFixed(2)}",
                        style: TextStyle(
                          color: e.type == 'receita'
                              ? Colors.green
                              : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete, color: Colors.red),
                        onPressed: () => confirmDelete(e.id!),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
