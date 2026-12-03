import '../models/comparison_record.dart';

abstract interface class CloudSyncStore {
  Future<List<ComparisonRecord>> allForSync(String userId);

  Future<void> markSynced(String clientId, String userId);

  Future<void> markDeleted(String clientId, String userId);

  Future<void> removeByClientId(String clientId, String userId);

  Future<void> saveCloudRecord(ComparisonRecord record, String userId);
}
