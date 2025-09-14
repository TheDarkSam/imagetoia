import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: ImageUploadPage());
  }
}

class ImageUploadPage extends StatefulWidget {
  const ImageUploadPage({super.key});

  @override
  _ImageUploadPageState createState() => _ImageUploadPageState();
}

class _ImageUploadPageState extends State<ImageUploadPage> {
  File? _image;
  bool _loading = false;

  List<dynamic> _produtosGoogle = [];
  List<dynamic> _produtosShein = [];
  List<dynamic> _produtosShopee = [];

  final picker = ImagePicker();

  Future<void> _getImage(ImageSource source) async {
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
      });
    }
  }

  Future<void> _uploadImage() async {
    if (_image == null) return;

    setState(() {
      _loading = true;
    });

    var uri = Uri.parse(
      "http://10.0.2.2:8000/upload-image",
    ); // ajuste se usar no celular físico
    var request = http.MultipartRequest('POST', uri);
    request.files.add(await http.MultipartFile.fromPath('file', _image!.path));

    try {
      var response = await request.send();
      final respStr = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final data = jsonDecode(respStr);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Classe: ${data['classe_predita']} (confiança ${(data['confianca'] * 100).toStringAsFixed(1)}%)",
            ),
          ),
        );

        // depois de classificar, já busca produtos relacionados
        await _buscarProdutos(data['classe_predita']);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erro no upload: ${response.statusCode}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erro: $e")));
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _buscarProdutos(String categoria) async {
    final url = Uri.parse("http://10.0.2.2:8000/buscar-produtos");

    final body = jsonEncode({
      "categoria": categoria,
      "genero": "feminina",
      "cor": "vermelha",
      "estilo": "casual",
    });

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: body,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _produtosGoogle = data["google_shopping"] ?? [];
          _produtosShein = data["shein"] ?? [];
          _produtosShopee = data["shopee"] ?? [];
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erro ao buscar produtos: ${response.statusCode}"),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erro: $e")));
    }
  }

  Widget _buildProdutoList(String titulo, List<dynamic> produtos) {
    if (produtos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(8.0),
        child: Text("$titulo: Nenhum resultado encontrado."),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        for (var item in produtos)
          ListTile(
            leading: item["imagem"] != null
                ? Image.network(item["imagem"], width: 50, height: 50)
                : const Icon(Icons.image_not_supported),
            title: Text(item["titulo"] ?? ""),
            subtitle: Text(
              "${item["preco"]} ${item["moeda"]}\n${item["snippet"] ?? ""}",
            ),
            onTap: () async {
              final url = item["url"];
              if (url != null && await canLaunchUrl(Uri.parse(url))) {
                await launchUrl(
                  Uri.parse(url),
                  mode: LaunchMode.externalApplication,
                );
              }
            },
          ),
        const Divider(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Upload & Buscar Produtos")),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            if (_image != null) Image.file(_image!, height: 200),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () => _getImage(ImageSource.gallery),
                  child: const Text("Escolher da Galeria"),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () => _getImage(ImageSource.camera),
                  child: const Text("Tirar Foto"),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loading ? null : _uploadImage,
              child: _loading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Enviar Imagem e Buscar Produtos"),
            ),
            const Divider(),
            _buildProdutoList("Resultados Google Shopping", _produtosGoogle),
            _buildProdutoList("Resultados Shein", _produtosShein),
            _buildProdutoList("Resultados Shopee", _produtosShopee),
          ],
        ),
      ),
    );
  }
}
