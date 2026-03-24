import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rent_room/screens/login_screen.dart';
import 'package:rent_room/screens/home_screen.dart';
import 'package:rent_room/screens/tenant_home_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      name: 'login',
      builder: (BuildContext context, GoRouterState state) =>
          const LoginScreen(),
    ),
    GoRoute(
      path: '/home',
      name: 'home',
      builder: (BuildContext context, GoRouterState state) =>
          const HomeScreen(),
    ),
    GoRoute(
      path: '/tenant-home',
      name: 'tenant-home',
      builder: (BuildContext context, GoRouterState state) =>
          const TenantHomeScreen(),
    ),
  ],
);
