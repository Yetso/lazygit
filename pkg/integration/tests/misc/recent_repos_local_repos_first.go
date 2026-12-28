package misc

import (
	"path/filepath"

	"github.com/jesseduffield/lazygit/pkg/config"
	. "github.com/jesseduffield/lazygit/pkg/integration/components"
)

var RecentReposLocalReposFirst = NewIntegrationTest(NewIntegrationTestArgs{
	Description:  "The recent repositories menu lists the repos inside the current directory before the recent ones",
	ExtraCmdArgs: []string{},
	ExtraEnvVars: map[string]string{
		"SHOW_RECENT_REPOS": "true",
	},
	Skip: false,
	SetupConfig: func(cfg *config.AppConfig) {
		// the first entry is the repo we're in, so it isn't offered
		current, _ := filepath.Abs(".")
		other, _ := filepath.Abs("../other")
		localB, _ := filepath.Abs("local-b")
		_ = cfg.UpdateAppState(func(state *config.AppState) {
			state.RecentRepos = []string{current, localB, other}
		})
	},
	SetupRepo: func(shell *Shell) {
		shell.EmptyCommit("one")
		shell.CloneNonBare("other")
		shell.AddWorktree("master", "local-b", "branch-b")
		shell.RunCommand([]string{"git", "clone", ".", "local-a"})
		shell.CreateDir("not-a-repo")
	},
	Run: func(t *TestDriver, keys config.KeybindingConfig) {
		t.ExpectPopup().Menu().
			Title(Equals("Recent repositories")).
			Lines(
				Contains("─── In this directory"),
				Contains("local-a").Contains("master").IsSelected(),
				// Also a recent repo, but only listed once
				Contains("local-b").Contains("branch-b"),
				Equals(""),
				Contains("─── Recent"),
				Contains("other").Contains("master"),
				Contains("Cancel"),
			).
			Select(Contains("local-b")).
			Confirm()

		t.Views().Status().Content(Contains("branch-b"))

		// There are no repos inside this one, but its parent directory is a
		// repo, so its siblings are offered instead
		t.GlobalPress(keys.Universal.OpenRecentRepos)
		t.ExpectPopup().Menu().
			Title(Equals("Recent repositories")).
			Lines(
				Contains("─── In the parent directory"),
				Contains("local-a").Contains("master").IsSelected(),
				Equals(""),
				Contains("─── Recent"),
				Contains("repo").Contains("master"),
				Contains("other").Contains("master"),
				Contains("Cancel"),
			).
			Cancel()
	},
})
