# Remplacements Maubeuge

La branche sauvegarde-2026-12-09 pointe sur la version antérieure du site. La mise à jour conserve les lignes et les identifiants existants. En l’absence de sauvegarde des données, une suppression effective de compte ou d’annonce est définitive.

En cas d’incident de distribution, désactiver les alertes dans Administration. Contrôler les réponses de Resend et les envois en attente avant de réactiver. Le bouton concerne les nouvelles annonces. Les notifications individuelles de prise et d’annulation continuent.

Pour un retour complet, suspendre les publications pendant l’intervention. Republier le site depuis la branche de sauvegarde. Dans une transaction PostgreSQL, exécuter sql/retour.sql une seule fois après contrôle de la version en place. Ce retour rétablit les autorisations antérieures, y compris les règles de lecture et de modification très larges de la version précédente. Les modifications de données déjà validées restent en place. Le journal et la file sont conservés dans le schéma archivé.

Restaurer la version 4 de send-notification-email à partir de la copie de cette fonction conservée avant déploiement. Retirer les fonctions cpm-activation et cpm-alertes, puis rétablir le réglage antérieur des inscriptions uniquement si la réouverture est voulue. Vérifier la connexion, la consultation, les photos, la prise et l’annulation avant la reprise.
