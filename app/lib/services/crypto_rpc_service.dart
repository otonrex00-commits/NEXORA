import 'package:supabase_flutter/supabase_flutter.dart';

/// Authenticated, read-only access to NEXORA's Alchemy-backed RPC gateway.
///
/// This service deliberately exposes no transaction-broadcast method. Signing
/// and broadcasting will be added only after the local key-management layer is
/// implemented and reviewed.
class CryptoRpcService {
  CryptoRpcService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _functionName = 'nexora-crypto-rpc';

  Future<dynamic> call({
    required String chain,
    required String method,
    List<dynamic> params = const [],
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw const CryptoRpcException('Sign in to use blockchain data.');
    }

    final response = await _client.functions.invoke(
      _functionName,
      method: HttpMethod.post,
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
      body: {
        'chain': chain,
        'method': method,
        'params': params,
      },
    );

    final data = response.data;
    if (response.status < 200 || response.status >= 300) {
      final message = data is Map && data['error'] is String
          ? data['error'] as String
          : 'Blockchain provider request failed.';
      throw CryptoRpcException(message, statusCode: response.status);
    }

    if (data is Map && data.containsKey('error')) {
      final error = data['error'];
      final message = error is Map && error['message'] is String
          ? error['message'] as String
          : 'Blockchain RPC returned an error.';
      throw CryptoRpcException(message);
    }

    if (data is Map && data.containsKey('result')) return data['result'];
    return data;
  }

  Future<String> getChainId(String chain) async {
    final result = await call(chain: chain, method: 'eth_chainId');
    if (result is! String) {
      throw const CryptoRpcException('Invalid chain ID response.');
    }
    return result;
  }

  Future<String> getEvmNativeBalance({
    required String chain,
    required String address,
  }) async {
    final result = await call(
      chain: chain,
      method: 'eth_getBalance',
      params: [address, 'latest'],
    );
    if (result is! String) {
      throw const CryptoRpcException('Invalid balance response.');
    }
    return result;
  }

  Future<int> getEvmBlockNumber(String chain) async {
    final result = await call(chain: chain, method: 'eth_blockNumber');
    if (result is! String) {
      throw const CryptoRpcException('Invalid block number response.');
    }
    return int.parse(result.replaceFirst('0x', ''), radix: 16);
  }

  Future<int> getSolanaLamports(String address) async {
    final result = await call(
      chain: 'solana',
      method: 'getBalance',
      params: [address, {'commitment': 'confirmed'}],
    );
    if (result is! Map || result['value'] is! num) {
      throw const CryptoRpcException('Invalid Solana balance response.');
    }
    return (result['value'] as num).toInt();
  }
}

class CryptoRpcException implements Exception {
  const CryptoRpcException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
