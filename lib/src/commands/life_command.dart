import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

// ---------------------------------------------------------------------------
// Campus Card & Transactions
// ---------------------------------------------------------------------------

class CardCommand extends Command<int> {
  CardCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_CardInfoCommand(contextProvider));
    addSubcommand(_CardPaycodeCommand(contextProvider));
    addSubcommand(_CardTransactionsCommand(contextProvider));
    addSubcommand(_CardRechargeWeChatCommand(contextProvider));
    addSubcommand(_CardRechargeAlipayCommand(contextProvider));
    addSubcommand(_CardOrderStatusCommand(contextProvider));
  }

  @override
  String get name => 'card';

  @override
  String get description => 'Query campus card balance, payment code, transactions, and recharge.';
}

class _CardInfoCommand extends ChilleastCommand {
  _CardInfoCommand(super.contextProvider) {
    argParser.addFlag('refresh', defaultsTo: false, help: 'Bypass local cache.');
  }

  @override
  String get name => 'info';

  @override
  String get description => 'Fetch campus card balance and account info.';

  @override
  String get commandPath => 'card info';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final info = await ctx.api.campusCard.fetchRechargeInfo(
      forceRefresh: argResults?.flag('refresh') ?? false,
    );
    return ok(ctx, info);
  }
}

class _CardPaycodeCommand extends ChilleastCommand {
  _CardPaycodeCommand(super.contextProvider) {
    argParser.addFlag('refresh', defaultsTo: false, help: 'Force refresh QR code.');
  }

  @override
  String get name => 'paycode';

  @override
  String get description => 'Fetch virtual campus card payment code.';

  @override
  String get commandPath => 'card paycode';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final code = await ctx.api.campusCard.fetchPaymentCode(
      forceRefresh: argResults?.flag('refresh') ?? false,
    );
    return ok(ctx, code);
  }
}

class _CardTransactionsCommand extends ChilleastCommand {
  _CardTransactionsCommand(super.contextProvider) {
    argParser
      ..addOption('begin', help: 'Begin date (yyyy-MM-dd).', mandatory: true)
      ..addOption('end', help: 'End date (yyyy-MM-dd).', mandatory: true)
      ..addOption('trade-type', defaultsTo: '0', help: 'Transaction trade type code.');
  }

  @override
  String get name => 'transactions';

  @override
  String get description => 'Query campus card transaction history.';

  @override
  String get commandPath => 'card transactions';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final list = await ctx.api.transactions.queryTransactions(
      beginDate: requireOption('begin'),
      endDate: requireOption('end'),
      tradeType: argResults?.option('trade-type') ?? '0',
    );
    return ok(ctx, list);
  }
}

class _CardRechargeWeChatCommand extends ChilleastCommand {
  _CardRechargeWeChatCommand(super.contextProvider) {
    argParser.addOption('amount', help: 'Recharge amount in RMB.', mandatory: true);
  }

  @override
  String get name => 'recharge-wechat';

  @override
  String get description => 'Create a WeChat H5 recharge order for the campus card.';

  @override
  String get commandPath => 'card recharge-wechat';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final amount = requireDoubleOption('amount');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'channel': 'wechat', 'amountRmb': amount},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    final order = await ctx.api.campusCard.createWeChatOrder(amount);
    return ok(ctx, <String, dynamic>{
      'mwebUrl': order.mwebUrl,
      'partnerjourno': order.partnerjourno,
      'returnurl': order.returnurl,
    });
  }
}

class _CardRechargeAlipayCommand extends ChilleastCommand {
  _CardRechargeAlipayCommand(super.contextProvider) {
    argParser.addOption('amount', help: 'Recharge amount in RMB.', mandatory: true);
  }

  @override
  String get name => 'recharge-alipay';

  @override
  String get description => 'Generate an Alipay recharge form for the campus card.';

  @override
  String get commandPath => 'card recharge-alipay';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final amount = requireDoubleOption('amount');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'channel': 'alipay', 'amountRmb': amount},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    final formHtml = await ctx.api.campusCard.getAlipayForm(amount);
    return ok(ctx, <String, dynamic>{'formHtml': formHtml});
  }
}

class _CardOrderStatusCommand extends ChilleastCommand {
  _CardOrderStatusCommand(super.contextProvider) {
    argParser.addOption('paycode', help: 'Virtual card paycode.', mandatory: true);
  }

  @override
  String get name => 'order-status';

  @override
  String get description => 'Query virtual card payment code order status.';

  @override
  String get commandPath => 'card order-status';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final status = await ctx.api.campusCard.queryOrderStatus(requireOption('paycode'));
    return ok(ctx, status);
  }
}

// ---------------------------------------------------------------------------
// Dormitory
// ---------------------------------------------------------------------------

class DormCommand extends Command<int> {
  DormCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_DormInfoCommand(contextProvider));
  }

  @override
  String get name => 'dorm';

  @override
  String get description => 'Query dormitory assignment information.';
}

class _DormInfoCommand extends ChilleastCommand {
  _DormInfoCommand(super.contextProvider) {
    argParser.addFlag('refresh', defaultsTo: false, help: 'Bypass local cache.');
  }

  @override
  String get name => 'info';

  @override
  String get description => 'Fetch student dormitory room and bed info.';

  @override
  String get commandPath => 'dorm info';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final info = await ctx.api.dormitory.fetchDormitoryInfo(
      forceRefresh: argResults?.flag('refresh') ?? false,
    );
    return ok(ctx, info);
  }
}

// ---------------------------------------------------------------------------
// Electricity
// ---------------------------------------------------------------------------

class ElectricityCommand extends Command<int> {
  ElectricityCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ElectricityAreasCommand(contextProvider));
    addSubcommand(_ElectricityBuildingsCommand(contextProvider));
    addSubcommand(_ElectricityRoomsCommand(contextProvider));
    addSubcommand(_ElectricityBalanceCommand(contextProvider));
    addSubcommand(_ElectricitySavedCommand(contextProvider));
    addSubcommand(_ElectricityRechargeCommand(contextProvider));
  }

  @override
  String get name => 'electricity';

  @override
  String get description => 'Query dormitory electricity balance and recharge electricity.';
}

class _ElectricityAreasCommand extends ChilleastCommand {
  _ElectricityAreasCommand(super.contextProvider);

  @override
  String get name => 'areas';

  @override
  String get description => 'List electricity campus/apartment areas.';

  @override
  String get commandPath => 'electricity areas';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final areas = await ctx.api.electricity.getAreas();
    return ok(ctx, areas);
  }
}

class _ElectricityBuildingsCommand extends ChilleastCommand {
  _ElectricityBuildingsCommand(super.contextProvider) {
    argParser.addOption('area', help: 'Area name.', mandatory: true);
  }

  @override
  String get name => 'buildings';

  @override
  String get description => 'List electricity buildings under an area.';

  @override
  String get commandPath => 'electricity buildings';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final buildings = await ctx.api.electricity.getBuildings(requireOption('area'));
    return ok(ctx, buildings);
  }
}

class _ElectricityRoomsCommand extends ChilleastCommand {
  _ElectricityRoomsCommand(super.contextProvider) {
    argParser
      ..addOption('area', help: 'Area name.', mandatory: true)
      ..addOption('building', help: 'Building name.', mandatory: true);
  }

  @override
  String get name => 'rooms';

  @override
  String get description => 'List electricity rooms under an area and building.';

  @override
  String get commandPath => 'electricity rooms';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final rooms = await ctx.api.electricity.getRooms(
      requireOption('area'),
      requireOption('building'),
    );
    return ok(ctx, rooms);
  }
}

class _ElectricityBalanceCommand extends ChilleastCommand {
  _ElectricityBalanceCommand(super.contextProvider) {
    argParser
      ..addOption('area', help: 'Area name (optional if --slot is saved).')
      ..addOption('building', help: 'Building name.')
      ..addOption('room', help: 'Room ID.')
      ..addOption('mertype', defaultsTo: '1', help: 'Meter type (default 1).')
      ..addOption('slot', help: 'Optional saved room slot (0 or 1).');
  }

  @override
  String get name => 'balance';

  @override
  String get description => 'Query current electricity balance for a room or saved slot.';

  @override
  String get commandPath => 'electricity balance';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final slot = optionalIntOption('slot');
    var area = argResults?.option('area')?.trim();
    var building = argResults?.option('building')?.trim();
    var room = argResults?.option('room')?.trim();
    var mertype = argResults?.option('mertype')?.trim() ?? '1';

    if ((area == null || area.isEmpty) && slot != null) {
      final saved = await ctx.api.electricity.getSavedRoom(slot: slot);
      if (saved == null) {
        throw UsageException('No saved electricity room in slot $slot.', usage);
      }
      area = saved.areaName;
      building = saved.buildingName;
      room = saved.roomId;
      mertype = saved.mertype;
    }

    if (area == null || area.isEmpty || building == null || building.isEmpty || room == null || room.isEmpty) {
      throw UsageException(
        'Provide --area, --building, and --room (or --slot for a saved room).',
        usage,
      );
    }

    final balance = await ctx.api.electricity.getBalance(
      areaName: area,
      buildingName: building,
      roomId: room,
      mertype: mertype,
      slot: slot,
    );
    return ok(ctx, balance);
  }
}

class _ElectricitySavedCommand extends ChilleastCommand {
  _ElectricitySavedCommand(super.contextProvider);

  @override
  String get name => 'saved';

  @override
  String get description => 'Read locally saved electricity rooms and cached balances.';

  @override
  String get commandPath => 'electricity saved';

  @override
  Future<int> execute(CliContext ctx) async {
    final rooms = await ctx.api.electricity.getSavedRooms();
    final balances = await ctx.api.electricity.getSavedBalances();
    return ok(ctx, <String, dynamic>{
      'rooms': rooms.map((r) => r?.toJson()).toList(),
      'balances': balances.map((b) => b?.toJson()).toList(),
    });
  }
}

class _ElectricityRechargeCommand extends ChilleastCommand {
  _ElectricityRechargeCommand(super.contextProvider) {
    argParser
      ..addOption('area', help: 'Area name.', mandatory: true)
      ..addOption('building', help: 'Building name.', mandatory: true)
      ..addOption('room', help: 'Room ID.', mandatory: true)
      ..addOption('room-name', help: 'Optional display room name.')
      ..addOption('mertype', defaultsTo: '1', help: 'Meter type (default 1).')
      ..addOption('amount', help: 'Amount in RMB.', mandatory: true)
      ..addOption('slot', help: 'Optional saved slot.');
  }

  @override
  String get name => 'recharge';

  @override
  String get description => 'Recharge dormitory electricity using campus card balance.';

  @override
  String get commandPath => 'electricity recharge';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final area = requireOption('area');
    final building = requireOption('building');
    final room = requireOption('room');
    final amount = requireDoubleOption('amount');
    final mertype = argResults?.option('mertype') ?? '1';

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'area': area,
        'building': building,
        'roomId': room,
        'mertype': mertype,
        'amountRmb': amount,
      },
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final success = await ctx.api.electricity.recharge(
      areaName: area,
      buildingName: building,
      roomId: room,
      roomName: argResults?.option('room-name'),
      mertype: mertype,
      amount: amount,
      slot: optionalIntOption('slot'),
    );
    return ok(ctx, <String, dynamic>{'recharged': success, 'amountRmb': amount});
  }
}

// ---------------------------------------------------------------------------
// Dormitory Hot Water
// ---------------------------------------------------------------------------

class HotWaterCommand extends Command<int> {
  HotWaterCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_HotWaterRecordsCommand(contextProvider));
    addSubcommand(_HotWaterStartCommand(contextProvider));
    addSubcommand(_HotWaterStopCommand(contextProvider));
  }

  @override
  String get name => 'hot-water';

  @override
  String get description => 'Control dormitory hot water valve and query consumption records.';
}

class _HotWaterRecordsCommand extends ChilleastCommand {
  _HotWaterRecordsCommand(super.contextProvider);

  @override
  String get name => 'records';

  @override
  String get description => 'Fetch hot water consumption records (newest first).';

  @override
  String get commandPath => 'hot-water records';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final records = await ctx.api.hotWater.getRecords();
    return ok(ctx, records);
  }
}

class _HotWaterStartCommand extends ChilleastCommand {
  _HotWaterStartCommand(super.contextProvider) {
    argParser.addOption(
      'poscode',
      help: '6-digit hot water terminal device code.',
      mandatory: true,
    );
  }

  @override
  String get name => 'start';

  @override
  String get description => 'Open the hot water valve for a terminal device.';

  @override
  String get commandPath => 'hot-water start';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'poscode',
          type: 'string',
          description: '6-digit hot water terminal device code.',
          required: true,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final poscode = requireOption('poscode');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'poscode': poscode},
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final result = await ctx.api.hotWater.start(poscode);
    return ok(ctx, result);
  }
}

class _HotWaterStopCommand extends ChilleastCommand {
  _HotWaterStopCommand(super.contextProvider) {
    argParser.addOption(
      'poscode',
      help: '6-digit hot water terminal device code.',
      mandatory: true,
    );
  }

  @override
  String get name => 'stop';

  @override
  String get description => 'Close the hot water valve and settle the bill.';

  @override
  String get commandPath => 'hot-water stop';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'poscode',
          type: 'string',
          description: '6-digit hot water terminal device code.',
          required: true,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final poscode = requireOption('poscode');
    await ensureAuth(ctx);
    await ctx.api.hotWater.stop(poscode);
    return ok(ctx, <String, dynamic>{'stopped': true, 'poscode': poscode});
  }
}
