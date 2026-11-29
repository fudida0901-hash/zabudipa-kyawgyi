import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../network/api_client.dart';
import '../../features/stock_movements/data/stock_movements_repository.dart';
import '../../features/stock_movements/domain/stock_movement.dart';
import '../../features/products/domain/product.dart';
import 'local_database.dart';

enum StockSubmissionStatus { saved, queued }

class StockSubmissionResult {
  const StockSubmissionResult(this.status);

  final StockSubmissionStatus status;
  bool get queued => status == StockSubmissionStatus.queued;
}

class OfflineSyncService {
  OfflineSyncService({
    required this.repository,
    required this.database,
  });

  final StockMovementsRepository repository;
  final LocalDatabase database;
  bool _syncing = false;

  Future<StockSubmissionResult> submit({
    required StockMovementType type,
    required Product product,
    required ProductPackaging packaging,
    required int packageCount,
    required DateTime transactionDate,
    StockOutType? stockOutType,
    String? note,
    required String idempotencyKey,
  }) async {
    final payload = StockMovementsRepository.payload(
      type: type,
      productId: product.id,
      packagingId: packaging.id,
      packageCount: packageCount,
      transactionDate: transactionDate,
      stockOutType: stockOutType,
      note: note,
      idempotencyKey: idempotencyKey,
    );
    try {
      await repository.createPayload(payload);
      return const StockSubmissionResult(StockSubmissionStatus.saved);
    } on ApiException {
      rethrow;
    } catch (_) {
      await database.enqueueStockMovement(payload);
      return const StockSubmissionResult(StockSubmissionStatus.queued);
    }
  }

  Future<void> syncPending() async {
    if (_syncing) return;
    _syncing = true;
    try {
      while (true) {
        final item = await database.claimNextStockMovement();
        if (item == null) return;
        final id = item['id']! as int;
        final payload = item['payload']! as Map<String, dynamic>;
        try {
          await repository.createPayload(payload);
          await database.markStockMovementSynced(id);
        } on ApiException catch (error) {
          // HTTP validation, authorization, and stock conflicts are server
          // decisions. Preserve them for review instead of retrying forever.
          await database.markStockMovementFailed(id, error.message);
        } catch (error) {
          await database.markStockMovementPending(id, '$error');
          return;
        }
      }
    } finally {
      _syncing = false;
    }
  }
}

class OfflineSyncCoordinator {
  OfflineSyncCoordinator(this.service);

  final OfflineSyncService service;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _timer;

  Future<void> start() async {
    await service.syncPending();
    _subscription = Connectivity().onConnectivityChanged.listen((_) {
      unawaited(service.syncPending());
    });
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(service.syncPending());
    });
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _timer?.cancel();
  }
}
