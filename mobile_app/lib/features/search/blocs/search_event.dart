import 'package:equatable/equatable.dart';
import '../../dashboard/repository/models/document_item.dart';

abstract class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => [];
}

class SearchQuerySubmitted extends SearchEvent {
  final String query;
  final List<DocumentItem> libraryDocs;

  const SearchQuerySubmitted(this.query, {this.libraryDocs = const []});

  @override
  List<Object?> get props => [query, libraryDocs];
}

class SearchCategoryChanged extends SearchEvent {
  final DocumentFilterCategory category;

  const SearchCategoryChanged(this.category);

  @override
  List<Object?> get props => [category];
}

class SearchClearQuery extends SearchEvent {
  const SearchClearQuery();
}

class SearchRetry extends SearchEvent {
  final List<DocumentItem> libraryDocs;

  const SearchRetry({this.libraryDocs = const []});

  @override
  List<Object?> get props => [libraryDocs];
}

class SearchToggleSelectionMode extends SearchEvent {
  final bool enable;

  const SearchToggleSelectionMode(this.enable);

  @override
  List<Object?> get props => [enable];
}

class SearchToggleDocumentSelection extends SearchEvent {
  final String documentId;

  const SearchToggleDocumentSelection(this.documentId);

  @override
  List<Object?> get props => [documentId];
}

class SearchDeleteSelectedDocuments extends SearchEvent {
  const SearchDeleteSelectedDocuments();
}

class SearchDeleteSingleDocument extends SearchEvent {
  final String documentId;

  const SearchDeleteSingleDocument(this.documentId);

  @override
  List<Object?> get props => [documentId];
}
