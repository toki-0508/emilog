import 'dart:convert';

enum TagDirection { increase, decrease, stabilize }

String tagDirectionLabel(TagDirection direction) {
  switch (direction) {
    case TagDirection.increase:
      return '増やしたい';
    case TagDirection.decrease:
      return '減らしたい';
    case TagDirection.stabilize:
      return '整えたい';
  }
}

TagDirection tagDirectionFromString(String value) {
  switch (value) {
    case 'increase':
      return TagDirection.increase;
    case 'decrease':
      return TagDirection.decrease;
    default:
      return TagDirection.stabilize;
  }
}

class Tag {
  Tag({
    required this.id,
    required this.name,
    required this.direction,
    required this.colorValue,
    this.isFavorite = false,
  });

  final int id;
  String name;
  TagDirection direction;
  int colorValue;
  bool isFavorite;

  factory Tag.fromJson(Map<String, dynamic> json) {
    return Tag(
      id: json['id'] as int,
      name: json['name'] as String,
      direction: tagDirectionFromString(json['direction'] as String),
      colorValue: json['colorValue'] as int,
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'direction': direction.name,
      'colorValue': colorValue,
      'isFavorite': isFavorite,
    };
  }

  String toJsonString() => json.encode(toJson());
}
