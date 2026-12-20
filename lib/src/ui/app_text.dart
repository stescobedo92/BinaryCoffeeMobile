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

  // Navigation
  String get lightMode => es ? 'Modo claro' : 'Light mode';
  String get darkMode => es ? 'Modo oscuro' : 'Dark mode';
  String get language => es ? 'Idioma' : 'Language';
  String get profile => es ? 'Perfil' : 'Profile';
  String get home => es ? 'Inicio' : 'Home';
  String get explore => es ? 'Explorar' : 'Explore';
  String get library => es ? 'Biblioteca' : 'Library';
  String get saved => es ? 'Guardados' : 'Saved';
  String get history => es ? 'Historial' : 'History';
  String get offline => 'Offline';
  String get notes => es ? 'Notas' : 'Notes';
  String get podcasts => 'Podcasts';

  // Podcast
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
  String get speed => es ? 'Velocidad' : 'Speed';
  String get rewind15 => es ? 'Retroceder 15 s' : 'Back 15 s';
  String get forward30 => es ? 'Avanzar 30 s' : 'Forward 30 s';
  String resumeAt(String time) => es ? 'Sigue en $time' : 'Resumes at $time';

  // Library
  String get savedEmpty => es
      ? 'Guarda artículos para leerlos después.'
      : 'Save articles to read later.';
  String get historyEmpty => es
      ? 'Los artículos que abras aparecerán aquí.'
      : 'Articles you open will appear here.';
  String get offlineEmpty => es
      ? 'Descarga el blog para leerlo y buscar sin conexión.'
      : 'Download the blog to read and search it without connection.';
  String offlineReady(int count) => es
      ? '$count artículos disponibles sin conexión'
      : '$count articles available offline';
  String updatedOn(String date) => es ? 'Actualizado: $date' : 'Updated: $date';
  String get offlineImages => es
      ? 'Las imágenes se guardan al abrir cada artículo.'
      : 'Images are stored when you open each article.';
  String get download => es ? 'Descargar' : 'Download';
  String get update => es ? 'Actualizar' : 'Update';
  String get downloading => es ? 'Descargando…' : 'Downloading…';
  String get showingOffline => es
      ? 'Sin conexión: ves la copia del dispositivo'
      : 'No connection: showing the copy on this device';
  String get markRead => es ? 'Marcar como leído' : 'Mark as read';
  String get markUnread => es ? 'Marcar como no leído' : 'Mark as unread';
  String get read => es ? 'Leído' : 'Read';
  String get continueReading => es ? 'Continuar leyendo' : 'Continue reading';

  // Notes
  String get notesEmpty => es
      ? 'Selecciona texto en un artículo y pulsa Subrayar.'
      : 'Select text in an article and tap Highlight.';
  String get highlight => es ? 'Subrayar' : 'Highlight';
  String get highlighted =>
      es ? 'Guardado en tus notas' : 'Saved to your notes';
  String get addNote => es ? 'Añadir nota' : 'Add note';
  String get editNote => es ? 'Editar nota' : 'Edit note';
  String get yourNote => es ? 'Tu nota' : 'Your note';
  String get delete => es ? 'Eliminar' : 'Delete';
  String get cancel => es ? 'Cancelar' : 'Cancel';
  String get myNotes =>
      es ? 'Mis notas de Binary Coffee' : 'My Binary Coffee notes';
  String get exportNotes => es ? 'Exportar' : 'Export';
  String get copyMarkdown => es ? 'Copiar como Markdown' : 'Copy as Markdown';
  String get shareFile => es ? 'Compartir archivo' : 'Share file';

  // Explore
  String get articleOfTheDay => es ? 'Artículo del día' : 'Article of the day';
  String get surpriseMe => es ? 'Sorpréndeme' : 'Surprise me';
  String get readingPaths => es ? 'Rutas de lectura' : 'Reading paths';
  String get thisWeekYearsAgo =>
      es ? 'Esta semana, años atrás' : 'This week, years ago';
  String yearsAgo(int years) => es
      ? (years == 1 ? 'Hace 1 año' : 'Hace $years años')
      : (years == 1 ? '1 year ago' : '$years years ago');
  String pathProgress(int read, int total) =>
      es ? '$read de $total leídos' : '$read of $total read';
  String get startPath => es ? 'Empezar' : 'Start';
  String get continuePath => es ? 'Continuar' : 'Continue';
  String get pathFinished => es ? 'Ruta completada' : 'Path completed';
  String get recentComments => es ? 'Comentarios recientes' : 'Recent comments';
  String newReplies(int count) => es
      ? (count == 1 ? '1 respuesta nueva' : '$count respuestas nuevas')
      : (count == 1 ? '1 new reply' : '$count new replies');
  String get exploreEmpty => es
      ? 'Necesitas conexión la primera vez para descargar el blog.'
      : 'You need a connection the first time to download the blog.';

  // Feed
  String get newArticles =>
      es ? 'Hay artículos nuevos' : 'New articles available';
  String get clear => es ? 'Limpiar' : 'Clear';
  String get mostViewed => es ? 'Más vistos' : 'Most viewed';
  String get mostCommented => es ? 'Más comentados' : 'Most commented';
  String get mostLiked => es ? 'Más gustados' : 'Most liked';
  String get searchArticles => es ? 'Buscar artículos' : 'Search articles';
  String get filters => es ? 'Filtros' : 'Filters';
  String get filterByTag => es ? 'Filtrar por tag' : 'Filter by tag';
  String get removeSaved => es ? 'Quitar guardado' : 'Remove saved';
  String get save => es ? 'Guardar' : 'Save';
  String get share => es ? 'Compartir' : 'Share';
  String get openSite =>
      es ? 'Abrir en binarycoffee.dev' : 'Open on binarycoffee.dev';
  String get noMore => es ? 'No hay más artículos' : 'No more articles';
  String noResults(String query) =>
      es ? 'Sin resultados para "$query"' : 'No results for "$query"';
  String get loadMore => es ? 'Cargar más' : 'Load more';
  String get retry => es ? 'Reintentar' : 'Retry';
  String authorPosts(String name) => es ? 'Posts de $name' : '$name posts';

  // Article
  String get article => es ? 'Artículo' : 'Article';
  String get normalView => es ? 'Vista normal' : 'Normal view';
  String get readingMode => es ? 'Modo lectura' : 'Reading mode';
  String get more => es ? 'Más' : 'More';
  String get contents => es ? 'Contenido' : 'Contents';
  String get resumedReading =>
      es ? 'Sigues donde lo dejaste' : 'Picking up where you left off';
  String get fromTheStart => es ? 'Desde el inicio' : 'From the start';
  String get minRead => es ? 'min lectura' : 'min read';
  String get related => es ? 'Relacionados' : 'Related';
  String get copyCode => es ? 'Copiar código' : 'Copy code';
  String get copied => es ? 'Copiado' : 'Copied';
  String get listen => es ? 'Escuchar' : 'Listen';
  String get noVoice => es
      ? 'Este sistema no tiene una voz instalada'
      : 'This system has no voice installed';
  String get stop => es ? 'Detener' : 'Stop';
  String get previousSentence => es ? 'Frase anterior' : 'Previous sentence';
  String get nextSentence => es ? 'Frase siguiente' : 'Next sentence';
  String translateTo(String code) => code == 'es'
      ? (es ? 'Traducir al español' : 'Translate to Spanish')
      : (es ? 'Traducir al inglés' : 'Translate to English');
  String get translating => es
      ? 'Traduciendo… La primera vez se descarga el idioma.'
      : 'Translating… The first time the language is downloaded.';
  String get translated =>
      es ? 'Traducción automática' : 'Automatic translation';
  String get showOriginal => es ? 'Ver original' : 'Show original';

  // Comments
  String commentsCount(int count) =>
      es ? 'Comentarios ($count)' : 'Comments ($count)';
  String get noComments => es ? 'Sin comentarios aún' : 'No comments yet';
  String get writeComment => es
      ? 'Escribe un comentario (admite Markdown)'
      : 'Write a comment (Markdown works)';
  String get comment => es ? 'Comentar' : 'Comment';
  String get reply => es ? 'Responder' : 'Reply';
  String get signInToComment =>
      es ? 'Inicia sesión para comentar' : 'Sign in to comment';

  // Account
  String get myProfile => es ? 'Mi perfil' : 'My profile';
  String get filterPosts => es ? 'Filtrar posts' : 'Filter posts';
  String get confirmed => es ? 'confirmado' : 'confirmed';
  String get dailyReminder => es ? 'Recordatorio diario' : 'Daily reminder';
  String reminderAt(String time) => es
      ? 'Un artículo cada día, sobre las $time'
      : 'One article every day, around $time';
  String get reminderOff => es
      ? 'Recibe un artículo del archivo cada día'
      : 'Get an article of the archive every day';
  String get reminderDenied => es
      ? 'Permite las notificaciones en los ajustes del sistema'
      : 'Allow notifications in the system settings';
  String get changeTime => es ? 'Cambiar hora' : 'Change time';
  String get myPosts => es ? 'Mis posts' : 'My posts';
  String get myDrafts => es ? 'Mis borradores' : 'My drafts';
  String get stats => es ? 'Estadísticas' : 'Stats';
  String get subscribe => es ? 'Suscribirme' : 'Subscribe';
  String get logout => es ? 'Cerrar sesión' : 'Sign out';
  String get signIn => es ? 'Iniciar sesión' : 'Sign in';
  String get signInCopy => es
      ? 'Continúa con tu cuenta para comentar, dar like y crear borradores.'
      : 'Continue with your account to comment, like, and create drafts.';
  String get continueGithub =>
      es ? 'Continuar con GitHub' : 'Continue with GitHub';
  String get finishInBrowser => es
      ? 'Termina de iniciar sesión en el navegador.'
      : 'Finish signing in with your browser.';
  String get backToApp => es
      ? 'Listo. Ya puedes cerrar esta ventana y volver a la app.'
      : 'Done. You can close this window and go back to the app.';
  String get signInFailed =>
      es ? 'No se completó el inicio de sesión' : 'Sign in was not completed';
  String get sessionExpired => es
      ? 'Tu sesión ha caducado. Inicia sesión de nuevo.'
      : 'Your session expired. Sign in again.';
  String get done => es ? 'Listo' : 'Done';
  String get githubSignedIn =>
      es ? 'Sesión iniciada con GitHub' : 'Signed in with GitHub';
  String get close => es ? 'Cerrar' : 'Close';

  // Statistics
  String get articles => es ? 'Artículos' : 'Articles';
  String get views => es ? 'Vistas' : 'Views';
  String get likes => 'Likes';
  String get comments => es ? 'Comentarios' : 'Comments';
  String get averageViews => es ? 'Vistas por artículo' : 'Views per article';
  String get writtenMinutes => es ? 'Minutos de lectura' : 'Minutes of reading';
  String get topTags => es ? 'Temas' : 'Subjects';
  String get byYear => es ? 'Publicados por año' : 'Published by year';
  String get noArticles =>
      es ? 'Aún no hay artículos publicados' : 'No published articles yet';

  // Drafts
  String get draft => es ? 'Borrador' : 'Draft';
  String get newDraft => es ? 'Nuevo borrador' : 'New draft';
  String get untitled => es ? 'Sin título' : 'Untitled';
  String get draftsEmpty => es
      ? 'Escribe un artículo: se guarda solo mientras escribes.'
      : 'Write an article: it is saved while you type.';
  String get title => es ? 'Título' : 'Title';
  String get edit => es ? 'Editar' : 'Edit';
  String get preview => es ? 'Vista previa' : 'Preview';
  String get markdownContent => es ? 'Contenido Markdown' : 'Markdown content';
  String get savedOnDevice =>
      es ? 'Guardado en el dispositivo' : 'Saved on this device';
  String get savedOnBlog => es ? 'Guardado en el blog' : 'Saved to the blog';
  String get uploadDraft => es ? 'Guardar en el blog' : 'Save to the blog';
  String get needsTitleAndBody => es
      ? 'Escribe un título y el contenido primero'
      : 'Write a title and the content first';
  String get publishHint => es
      ? 'Publícalo cuando quieras desde el panel de binarycoffee.dev.'
      : 'Publish it whenever you want from the binarycoffee.dev dashboard.';
  String get discardDraft => es ? 'Descartar' : 'Discard';
  String get discardLocal => es
      ? 'Se borrará de este dispositivo. No se puede deshacer.'
      : 'It will be deleted from this device. This cannot be undone.';
  String get discardRemote => es
      ? 'Se quitará de este dispositivo. La copia del blog no se borra.'
      : 'It will be removed from this device. The copy in the blog stays.';
  String get banner => es ? 'Portada' : 'Banner';
  String get tags => 'Tags';
  String get bold => es ? 'Negrita' : 'Bold';
  String get italic => es ? 'Cursiva' : 'Italic';
  String get heading => es ? 'Título de sección' : 'Section heading';
  String get code => es ? 'Código' : 'Code';
  String get link => es ? 'Enlace' : 'Link';
  String get list => es ? 'Lista' : 'List';
  String get quote => es ? 'Cita' : 'Quote';
  String get image => es ? 'Imagen' : 'Image';
  String get uploadingImage => es ? 'Subiendo imagen…' : 'Uploading image…';
}
