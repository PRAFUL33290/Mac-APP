# Mac Nettoyeur

Petite app macOS (SwiftUI, macOS 13 Ventura ou plus récent) pour libérer de l'espace et comprendre pourquoi le Mac est lent.

## 1. Construire l'app (une seule fois)

1. Ouvrez **Terminal** (⌘ + Espace, tapez « Terminal »).
2. Installez les outils Apple si ce n'est pas déjà fait (gratuit, ~1 Go, quelques minutes) :
   ```bash
   xcode-select --install
   ```
3. Allez dans le dossier du projet (glissez le dossier `MacNettoyeur` dans le Terminal après `cd `) :
   ```bash
   cd ~/Downloads/MacNettoyeur
   ```
4. Lancez la construction :
   ```bash
   bash build.sh
   ```
5. Le Finder s'ouvre sur `Mac Nettoyeur.app` : glissez-la dans **Applications**.

## 2. Autorisations (recommandé)

macOS protège certains dossiers (Corbeille, sauvegardes iPhone). Pour que l'app puisse les mesurer :
**Réglages Système → Confidentialité et sécurité → Accès complet au disque → +** et ajoutez *Mac Nettoyeur*.
Sans ça, l'app fonctionne quand même : elle affiche « Taille inconnue » et vide la Corbeille via le Finder.

## 3. Les trois écrans

| Écran | Ce qu'il fait |
|---|---|
| **Nettoyage** | Caches, journaux, fichiers de développement (supprimés, ils se recréent seuls), vieux téléchargements et sauvegardes iPhone (mis à la Corbeille), vider la Corbeille. |
| **Gros fichiers** | Liste les plus gros fichiers de votre dossier personnel. Vous choisissez, ils vont dans la Corbeille. |
| **Performance** | Espace disque, mémoire et swap, durée depuis le dernier redémarrage, apps les plus gourmandes (avec bouton Quitter). |

## Ce que l'app ne fait volontairement PAS
- Toucher aux fichiers système (protégés par macOS, et inutile).
- « Purger la RAM » : macOS gère la mémoire mieux que n'importe quel outil ; vider la RAM ralentit en fait le Mac juste après.
- Supprimer définitivement vos fichiers personnels : ils passent toujours par la Corbeille.
