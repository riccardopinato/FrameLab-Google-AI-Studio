import 'package:go_router/go_router.dart';

import '../../features/catalog/presentation/catalog_detail_page.dart';
import '../../features/catalog/presentation/catalog_page.dart';
import '../../features/home/presentation/destination_placeholder_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/home/presentation/ideas_page.dart';
import '../../features/library/presentation/library_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import 'app_routes.dart';
import 'frame_lab_shell.dart';

final appRouter = GoRouter(
  initialLocation: AppRoutes.home.path,
  errorBuilder: (context, state) =>
      const DestinationPlaceholderPage(destination: AppDestination.home),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          FrameLabShell(navigationShell: navigationShell),
      branches: [
        for (final destination in AppDestination.values)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: destination.path,
                name: destination.routeName,
                builder: (context, state) => destination == AppDestination.home
                    ? const HomePage()
                    : destination == AppDestination.profile
                    ? const ProfilePage()
                    : destination == AppDestination.library
                    ? const LibraryPage()
                    : destination == AppDestination.explore
                    ? const CatalogPage()
                    : const IdeasPage(),
                routes: destination == AppDestination.explore || destination == AppDestination.library
                    ? [
                        GoRoute(
                          path: 'content/:contentId',
                          name: destination == AppDestination.explore
                              ? AppRoutes.exploreContentName
                              : AppRoutes.libraryContentName,
                          builder: (context, state) => CatalogDetailPage(
                            contentId: state.pathParameters['contentId'],
                            fallbackDestination: destination,
                          ),
                        ),
                      ]
                    : const [],
              ),
            ],
          ),
      ],
    ),
  ],
);
