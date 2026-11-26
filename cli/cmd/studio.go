package cmd

import (
	"github.com/spf13/cobra"
	"github.com/test-mesh/core/cli/cmd/studiolocal"
)

func init() {
	var dashboardURL string
	studio := &cobra.Command{
		Use:   "studio [workspace]",
		Short: "Open a local workspace in TestMesh Studio",
		Args:  cobra.MaximumNArgs(1),
		RunE: func(cmd *cobra.Command, args []string) error {
			workspace := "."
			if len(args) == 1 {
				workspace = args[0]
			}
			return studiolocal.Serve(cmd.Context(), workspace, dashboardURL, cmd.OutOrStdout())
		},
	}
	studio.Flags().StringVar(&dashboardURL, "dashboard-url", "http://127.0.0.1:8080", "Local Studio dashboard origin")
	rootCmd.AddCommand(studio)
}
