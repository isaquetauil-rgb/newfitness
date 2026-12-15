/// Busca no YouTube pelo nome do exercício. É só uma pesquisa: nenhum vídeo
/// específico é indicado pelo app.
Uri youtubeSearchUri(String exerciseName) => Uri.https(
  'www.youtube.com',
  '/results',
  {'search_query': '${exerciseName.trim()} execução correta'},
);
