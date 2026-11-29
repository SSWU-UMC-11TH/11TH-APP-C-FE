/// [9주차] [values]를 [convert]로 바꾸되, 한 번에 최대 [concurrency]개만 동시에 실행한다.
///
/// 결과는 입력과 같은 순서로 돌려준다. 즐겨찾기가 100개여도 TMDB 요청은
/// 한 번에 최대 5개만 나가도록 할 때 쓴다.
Future<List<R>> mapBounded<T, R>(
  Iterable<T> values,
  int concurrency,
  Future<R> Function(T value) convert,
) async {
  final input = values.toList(growable: false);
  if (input.isEmpty) return <R>[];
  if (concurrency <= 0) {
    throw ArgumentError.value(concurrency, 'concurrency', 'must be positive');
  }
  final output = List<R?>.filled(input.length, null);
  var next = 0;

  // worker 하나가 "다음 index를 가져와 변환"을 끝날 때까지 반복한다.
  Future<void> worker() async {
    while (true) {
      final index = next++;
      if (index >= input.length) return;
      output[index] = await convert(input[index]);
    }
  }

  final workers = List.generate(
    concurrency.clamp(1, input.length),
    (_) => worker(),
  );
  await Future.wait(workers);
  return output.cast<R>();
}
