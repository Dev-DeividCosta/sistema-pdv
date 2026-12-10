class UserData {
  final String name;
  final String taxId;
  final String phoneNumber;
  bool isNew;
  bool isVisited;

  UserData({
    required this.name,
    required this.taxId,
    required this.phoneNumber,
    this.isNew = false,
    this.isVisited = false,
  });
}
