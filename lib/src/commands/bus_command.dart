import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

class BusCommand extends Command<int> {
  BusCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_BusGpsCommand(contextProvider));
  }

  @override
  String get name => 'bus';

  @override
  String get description => 'Query live campus shuttle bus GPS telemetry and tracking.';
}

class _BusGpsCommand extends ChilleastCommand {
  _BusGpsCommand(super.contextProvider);

  @override
  String get name => 'gps';

  @override
  String get description => 'Fetch live campus bus GPS snapshot and tracker projection.';

  @override
  String get commandPath => 'bus gps';

  @override
  Future<int> execute(CliContext ctx) async {
    final snapshot = await ctx.api.campusBus.fetchLiveGps();
    final tracker = CampusBusTracker();
    final vehicles = tracker.process(snapshot);

    return ok(ctx, <String, dynamic>{
      'serverTime': snapshot.serverTime,
      'serviceHours': snapshot.serviceHoursText,
      'offlineBusIds': snapshot.offlineBusIds.toList(),
      'vehicles': vehicles.map((v) => <String, dynamic>{
            'id': v.id,
            'line': v.line,
            'pos': v.pos,
            'lat': v.point.lat,
            'lng': v.point.lng,
            'moving': v.moving,
            'offline': v.offline,
            'nearText': v.nearText,
          }).toList(),
      'rawPointsCount': snapshot.rawPoints.length,
    });
  }
}
