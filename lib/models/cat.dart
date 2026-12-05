import 'breed.dart';

class Cat {
  const Cat({required this.id, required this.imageUrl, required this.breed});

  final String id;
  final String imageUrl;
  final Breed breed;

  factory Cat.fromJson(Map<String, dynamic> json) {
    final breeds = json['breeds'];
    if (breeds is! List ||
        breeds.isEmpty ||
        breeds.first is! Map<String, dynamic>) {
      throw const FormatException('Cat has no breed');
    }
    final imageUrl = requiredText(json, 'url');
    final imageUri = Uri.tryParse(imageUrl);
    if (imageUri == null ||
        imageUri.scheme != 'https' ||
        imageUri.host.isEmpty) {
      throw const FormatException('Invalid image URL');
    }
    return Cat(
      id: requiredText(json, 'id'),
      imageUrl: imageUrl,
      breed: Breed.fromJson(breeds.first as Map<String, dynamic>),
    );
  }
}
