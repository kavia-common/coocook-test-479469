function renderUserOrgOption(data) {
    return data.map((elem) => ({
        id: elem.name,
        name: elem.name,
        mark: `${elem.display_name} (${elem.name})`,
        display: `<i class="material-icons">${
            elem.type === "user" ? "person" : "groups"
        }</i> {{label}}`,
    }));
}

setTimeout(() => {
    const ajaxAutocomplete = document.getElementById("user");
    ajaxAutocomplete.renderFunc = renderUserOrgOption;
}, 1_000);
