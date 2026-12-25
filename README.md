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

## 3. Les écrans

| Écran | Ce qu'il fait |
|---|---|
| **Nettoyage** | Caches, journaux, fichiers de développement (supprimés, ils se recréent seuls), vieux téléchargements et sauvegardes iPhone (mis à la Corbeille), vider la Corbeille. |
| **Gros fichiers** | Liste les plus gros fichiers de votre dossier personnel. Vous choisissez, ils vont dans la Corbeille. |
| **Démarrage** | Cherche ce qui rallonge la barre de chargement blanche (disque, pilotes, disques externes), désactive les programmes inutiles lancés au démarrage, et guide les réparations. |
| **Performance** | Espace disque, mémoire et swap, durée depuis le dernier redémarrage, apps les plus gourmandes (avec bouton Quitter), redémarrage sans rouvrir les anciennes fenêtres. |

### Accélérer la barre blanche du démarrage

Dans l'écran **Démarrage** :
- **Diagnostic** : branchement (interne ou externe, vitesse USB), état et type du disque, espace libre, pilotes ajoutés, disques externes branchés.
- **Programmes lancés au démarrage** : décochez ceux dont vous n'avez pas besoin, puis « Appliquer » (mot de passe demandé). Rien n'est supprimé, recochez pour revenir en arrière. Gardez votre antivirus, votre VPN et vos sauvegardes si vous vous en servez.
- **Réparer, dans l'ordre** : vérification du disque, disque de démarrage, mode sans échec, NVRAM (Mac Intel).

### Redémarrer sans rouvrir les anciennes fenêtres

Dans l'écran **Performance** :
- **L'interrupteur** « Ne pas rouvrir les anciennes fenêtres » change le réglage de macOS, pour vos redémarrages habituels (menu Pomme). Désactivez-le pour revenir au comportement d'origine.
- **Le bouton** « Tout fermer et redémarrer… » ferme d'abord toutes les apps, puis redémarre. C'est la méthode la plus sûre : il ne reste rien à rouvrir. Si un document n'est pas enregistré, le redémarrage est annulé.

Les apps choisies dans *Réglages Système → Général → Ouverture* (sous Catalina : *Préférences Système → Utilisateurs et groupes → Ouverture*) se lancent toujours : c'est une liste séparée.

### Relancer Chrome sans extensions

Dans l'écran **Performance**, la carte Chrome ferme puis rouvre Chrome sans ses extensions, avec les mêmes onglets. Rien n'est désinstallé : elles reviennent à la prochaine ouverture normale. Si Chrome redevient fluide, désactivez les extensions une par une dans `chrome://extensions` pour trouver la coupable.

## Ce que l'app ne fait volontairement PAS
- Toucher aux fichiers système (protégés par macOS, et inutile).
- « Purger la RAM » : macOS gère la mémoire mieux que n'importe quel outil ; vider la RAM ralentit en fait le Mac juste après.
- Supprimer définitivement vos fichiers personnels : ils passent toujours par la Corbeille.
