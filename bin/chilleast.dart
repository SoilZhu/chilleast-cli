import 'dart:io';

import 'package:chilleast_cli/chilleast_cli.dart';

Future<void> main(List<String> args) async {
  exitCode = await runCli(args);
}
