import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/search_results.dart';

/// The text in the global search field.
class SearchQueryController extends Notifier<String> {
  @override
  String build() => '';

  void update(String query) => state = query;

  void clear() => state = '';
}

final searchQueryProvider = NotifierProvider<SearchQueryController, String>(
  SearchQueryController.new,
);

/// Search results across the saved library and its chapters.
final searchResultsProvider = Provider<SearchResults>((ref) {
  final query = ref.watch(searchQueryProvider);
  final items = ref.watch(libraryOverviewProvider).asData?.value ?? const [];
  return searchLibrary(items, query);
});
