import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../layout/responsive.dart';

import '../../data/models/nutrition.dart';
import '../../data/models/workout.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/arena/presentation/arena_detail_screen.dart';
import '../../features/arena/presentation/arena_screen.dart';
import '../../features/arena/presentation/ladder_screen.dart';
import '../../features/coach/presentation/coach_screen.dart';
import '../../features/diet/presentation/diet_screen.dart';
import '../../features/diet/presentation/food_search_screen.dart';
import '../../features/home/presentation/app_shell.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/reminders_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/rewards/presentation/rewards_screen.dart';
import '../../features/social/presentation/chat_screen.dart';
import '../../features/social/presentation/friends_screen.dart';
import '../../features/social/presentation/social_screen.dart';
import '../../features/workout/presentation/active_workout_screen.dart';
import '../../features/workout/presentation/exercise_detail_screen.dart';
import '../../features/workout/presentation/exercise_picker_screen.dart';
import '../../features/workout/presentation/follow_along_screen.dart';
import '../../features/workout/presentation/routine_editor_screen.dart';
import '../../features/workout/presentation/week_planner_screen.dart';
import '../../features/workout/presentation/workout_complete_screen.dart';
import '../../features/workout/presentation/workout_screen.dart';

/// Route names, so no screen has to hardcode a path string.
abstract final class Routes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const workout = '/workout';
  static const diet = '/diet';
  static const arena = '/arena';
  static const progress = '/progress';

  static const activeWorkout = '/active-workout';
  static const followAlong = '/follow-along';
  static const workoutComplete = '/workout-complete';
  static const routineEditor = '/routine';
  static const exercisePicker = '/exercises';
  static const foodSearch = '/food-search';
  static const coach = '/coach';
  static const social = '/social';
  static const chat = '/chat';
  static const friends = '/friends';
  static const profile = '/profile';
  static const reminders = '/reminders';
  static const ladder = '/ladder';
  static const rewards = '/rewards';
  static const weekPlanner = '/week';
  static const library = '/library';
  static const homeLibrary = '/library?home=1';
  static const exerciseDetail = '/exercise';

  static String arenaDetail(String id) => '$arena/$id';
  static String routine(String id) => '$routineEditor/$id';
  static String chatThread(String id) => '$chat/$id';
  static String exercise(String id) => '$exerciseDetail/$id';
}

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: SplashScreen()),
      ),
      GoRoute(
        path: Routes.signIn,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: SignInScreen()),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: OnboardingScreen()),
      ),

      // The five bottom-nav tabs keep independent navigation stacks.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.workout, builder: (_, _) => const WorkoutScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.diet, builder: (_, _) => const DietScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.arena,
                builder: (_, _) => const ArenaScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        ArenaDetailScreen(challengeId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.progress, builder: (_, _) => const ProgressScreen())],
          ),
        ],
      ),

      // Full-screen flows, pushed above the shell.
      GoRoute(
        path: Routes.activeWorkout,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const ActiveWorkoutScreen()),
      ),
      // Edge to edge at every size: it is meant to be read from the floor.
      GoRoute(
        path: Routes.followAlong,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const FollowAlongScreen(),
      ),
      GoRoute(
        path: Routes.workoutComplete,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: WorkoutCompleteScreen(session: state.extra! as WorkoutSession),
        ),
      ),
      GoRoute(
        path: '${Routes.routineEditor}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: RoutineEditorScreen(routineId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.exercisePicker,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const ExercisePickerScreen()),
      ),
      GoRoute(
        path: Routes.library,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          child: ExerciseLibraryScreen(homeOnly: state.uri.queryParameters['home'] == '1'),
        ),
      ),
      GoRoute(
        path: '${Routes.exerciseDetail}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          child: ExerciseDetailScreen(
            exerciseId: state.pathParameters['id']!,
            selectable: state.extra as bool? ?? false,
          ),
        ),
      ),
      GoRoute(
        path: Routes.foodSearch,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: FoodSearchScreen(slot: state.extra as MealSlot? ?? MealSlot.breakfast),
        ),
      ),
      GoRoute(
        path: Routes.coach,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const CoachScreen()),
      ),
      GoRoute(
        path: Routes.social,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const SocialScreen()),
      ),
      GoRoute(
        path: Routes.friends,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const FriendsScreen()),
      ),
      GoRoute(
        path: '${Routes.chat}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: ChatScreen(threadId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.profile,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const ProfileScreen()),
      ),
      GoRoute(
        path: Routes.reminders,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const RemindersScreen()),
      ),
      GoRoute(
        path: Routes.ladder,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const LadderScreen()),
      ),
      GoRoute(
        path: Routes.rewards,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const RewardsScreen()),
      ),
      GoRoute(
        path: Routes.weekPlanner,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const WeekPlannerScreen()),
      ),
    ],
  );
});
