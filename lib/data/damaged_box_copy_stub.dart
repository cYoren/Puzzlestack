/// The web has no box files to keep, so a box that will not open is left alone.
Future<bool> keepDamagedBoxFile(String name) async => false;

Future<bool> moveDamagedBoxFile(String name) async => false;

Future<bool> deleteDamagedBoxFiles(String name) async => true;
