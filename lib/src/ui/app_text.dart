import 'package:flutter/material.dart';

class TextScope extends InheritedWidget {
  const TextScope({super.key, required this.text, required super.child});
  final AppText text;

  @override
  bool updateShouldNotify(TextScope oldWidget) =>
      text.languageCode != oldWidget.text.languageCode;
}

extension AppTextContext on BuildContext {
  AppText get text =>
      dependOnInheritedWidgetOfExactType<TextScope>()?.text ?? AppText('en');
}

class AppText {
  AppText(String code) : languageCode = code == 'es' ? 'es' : 'en';
  final String languageCode;
  bool get es => languageCode == 'es';
  String get locale => es ? 'es' : 'en';
  String get lightMode => es ? 'Modo claro' : 'Light mode';
  String get darkMode => es ? 'Modo oscuro' : 'Dark mode';
  String get language => es ? 'Idioma' : 'Language';
  String get profile => es ? 'Perfil' : 'Profile';
  String get home => es ? 'Inicio' : 'Home';
  String get saved => es ? 'Guardados' : 'Saved';
  String get history => es ? 'Historial' : 'History';
  String get offline => 'Offline';
  String get podcasts => 'Podcasts';
  String get espacioBinario => 'Espacio Binario';
  String get podcastCopy => es
      ? 'Episodios del podcast de Binary Coffee publicados en Spotify.'
      : 'Binary Coffee podcast episodes published on Spotify.';
  String get podcastEmpty =>
      es ? 'No hay episodios disponibles.' : 'No episodes available.';
  String get openSpotify => es ? 'Abrir Spotify' : 'Open Spotify';
  String get nowPlaying => es ? 'Reproduciendo' : 'Now playing';
  String get play => es ? 'Reproducir' : 'Play';
  String get pause => es ? 'Pausar' : 'Pause';
  String get backToPodcasts => es ? 'Volver a podcasts' : 'Back to podcasts';
  String get draft => es ? 'Borrador' : 'Draft';
  String get savedEmpty => es
      ? 'Guarda articulos para leerlos despues.'
      : 'Save articles to read later.';
  String get historyEmpty => es
      ? 'Los articulos que abras apareceran aqui.'
      : 'Articles you open will appear here.';
  String get offlineEmpty => es
      ? 'Abre articulos para dejarlos disponibles offline.'
      : 'Open articles to make them available offline.';
  String get newArticles =>
      es ? 'Hay articulos nuevos' : 'New articles available';
  String get clear => es ? 'Limpiar' : 'Clear';
  String get mostViewed => es ? 'Mas vistos' : 'Most viewed';
  String get mostCommented => es ? 'Mas comentados' : 'Most commented';
  String get mostLiked => es ? 'Mas gustados' : 'Most liked';
  String get searchArticles => es ? 'Buscar articulos' : 'Search articles';
  String get filters => es ? 'Filtros' : 'Filters';
  String get filterByTag => es ? 'Filtrar por tag' : 'Filter by tag';
  String get removeSaved => es ? 'Quitar guardado' : 'Remove saved';
  String get save => es ? 'Guardar' : 'Save';
  String get share => es ? 'Compartir' : 'Share';
  String get openSite =>
      es ? 'Abrir en binarycoffee.dev' : 'Open on binarycoffee.dev';
  String get article => es ? 'Articulo' : 'Article';
  String get normalView => es ? 'Vista normal' : 'Normal view';
  String get readingMode => es ? 'Modo lectura' : 'Reading mode';
  String get minRead => es ? 'min lectura' : 'min read';
  String commentsCount(int count) =>
      es ? 'Comentarios ($count)' : 'Comments ($count)';
  String get noComments => es ? 'Sin comentarios aun' : 'No comments yet';
  String get writeComment => es ? 'Escribe un comentario' : 'Write a comment';
  String get comment => es ? 'Comentar' : 'Comment';
  String get myProfile => es ? 'Mi perfil' : 'My profile';
  String get filterPosts => es ? 'Filtrar posts' : 'Filter posts';
  String get confirmed => es ? 'confirmado' : 'confirmed';
  String get localNotifications =>
      es ? 'Notificaciones locales' : 'Local notifications';
  String get myPosts => es ? 'Mis posts' : 'My posts';
  String get stats => es ? 'Estadisticas' : 'Stats';
  String get subscribe => es ? 'Suscribirme' : 'Subscribe';
  String get logout => es ? 'Cerrar sesion' : 'Sign out';
  String get signIn => es ? 'Iniciar sesion' : 'Sign in';
  String get signInCopy => es
      ? 'Continua con tu cuenta para comentar, dar like y crear borradores.'
      : 'Continue with your account to comment, like, and create drafts.';
  String get continueGithub =>
      es ? 'Continuar con GitHub' : 'Continue with GitHub';
  String get done => es ? 'Listo' : 'Done';
  String get githubSignedIn =>
      es ? 'Sesion iniciada con GitHub' : 'Signed in with GitHub';
  String get close => es ? 'Cerrar' : 'Close';
  String get createDraft => es ? 'Crear borrador' : 'Create draft';
  String get title => es ? 'Titulo' : 'Title';
  String get edit => es ? 'Editar' : 'Edit';
  String get preview => 'Preview';
  String get markdownContent => es ? 'Contenido Markdown' : 'Markdown content';
  String get noMore => es ? 'No hay mas articulos' : 'No more articles';
  String get loadMore => es ? 'Cargar mas' : 'Load more';
  String get retry => es ? 'Reintentar' : 'Retry';
  String authorPosts(String name) => es ? 'Posts de $name' : '$name posts';
  String loadedStats(int posts, int views, int likes, int comments) => es
      ? 'Posts cargados: $posts\nViews: $views\nLikes: $likes\nComentarios: $comments'
      : 'Loaded posts: $posts\nViews: $views\nLikes: $likes\nComments: $comments';
}
