import 'package:flutter/material.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movie_page_footer.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:movielog/widgets/tmdb_poster_image.dart';
import 'package:provider/provider.dart';

class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final _text = TextEditingController();
  String _submittedQuery = '';
  String? _inputError;

  // 제출할 때만 요청. 빈 검색어는 서버에 보내지 않음
  void _submitSearch(String value) {
    final query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    setState(() {
      _inputError = null;
      _submittedQuery = query;
    });
    context.read<PagedMoviesViewModel>().loadInitial(query: query);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('영화 검색'), centerTitle: true),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _submitSearch,
                    decoration: InputDecoration(
                      labelText: '검색어',
                      errorText: _inputError,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _submitSearch(_text.text),
                  icon: const Icon(Icons.search),
                ),
              ],
            ),
          ),
          Expanded(
            child: Consumer<PagedMoviesViewModel>(
              builder: (context, vm, _) {
                switch (vm.phase) {
                  case LoadPhase.idle:
                    return const Center(child: Text('검색어를 입력해 주세요.'));
                  case LoadPhase.loading:
                    return const Center(child: CircularProgressIndicator());
                  case LoadPhase.error:
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(vm.errorMessage ?? '조회 오류입니다.'),
                          const SizedBox(height: 12),
                          MovieLogButton(
                            label: '다시 시도',
                            onPressed: () =>
                                vm.loadInitial(query: _submittedQuery),
                          ),
                        ],
                      ),
                    );
                  case LoadPhase.empty:
                    return const Center(child: Text('검색 결과가 없습니다.'));
                  case LoadPhase.ready:
                    return ListView.builder(
                      itemCount: vm.movies.length + 1,
                      itemBuilder: (context, index) {
                        if (index == vm.movies.length) {
                          return MoviePageFooter(vm: vm);
                        }
                        final movie = vm.movies[index];
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: TmdbPosterImage(
                              posterPath: movie.posterPath,
                              width: 48,
                              height: 72,
                            ),
                          ),
                          title: Text(movie.title),
                          subtitle: movie.releaseYear == null
                              ? null
                              : Text(movie.releaseYear!),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => widget.onOpenMovie(movie),
                        );
                      },
                    );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
